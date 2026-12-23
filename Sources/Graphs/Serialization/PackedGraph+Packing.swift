#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Copies the graph into a compact, read-only one that you can write to a file or send somewhere else.
        ///
        /// ```swift
        /// let map = try streets.packed(key: { streets[$0].name }, value: .property(\.meters))
        /// ```
        ///
        /// The copy keeps the order of the vertices and edges. An undirected graph becomes a graph with an edge in both directions.
        ///
        /// - Parameters:
        ///   - key: The key that identifies a vertex, different for each one.
        ///   - value: The number to keep on each edge. Pass `.none` to keep only the structure, in a `PackedGraph<Key, Never>`.
        /// - Returns: The compact graph.
        /// - Throws: ``SerializationError`` if two vertices have the same key, or an edge leads to a vertex that is not in the list.
        /// - Complexity: O(V log V + E)
        @inlinable
        public func packed<Key: Hashable & LosslessStringConvertible, Value: PackedGraphValue>(
            key: (VertexDescriptor) throws -> Key,
            value: CostDefinition<Self, Value>
        ) throws -> PackedGraph<Key, Value> {
            var contents = PackedGraphContents<Value.PackedBits>()
            var positions: [VertexDescriptor: UInt32] = [:]
            var order: [VertexDescriptor] = []
            for vertex in vertices() {
                positions[vertex] = UInt32(truncatingIfNeeded: order.count)
                order.append(vertex)
                contents.keys.append(try key(vertex).description)
            }
            for (position, vertex) in order.enumerated() {
                for edge in outgoingEdges(of: vertex) {
                    guard let destination = destination(of: edge), let end = positions[destination] else {
                        throw SerializationError.unknownVertexReference("\(self.destination(of: edge).map { "\($0)" } ?? "none")")
                    }
                    contents.sources.append(UInt32(truncatingIfNeeded: position))
                    contents.destinations.append(end)
                    if Value.self != Never.self { contents.values.append(value.costToExplore(edge, self).packedBits) }
                }
                contents.outgoingOffsets.append(UInt32(truncatingIfNeeded: contents.sources.count))
            }
            return try PackedGraph(contents.data(valueType: Value.packedType))
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable & LosslessStringConvertible {
        /// Copies the graph into a compact, read-only one, with its vertices as the keys.
        ///
        /// See ``packed(key:value:)`` for what the copy keeps.
        ///
        /// - Parameter value: The number to keep on each edge. Pass `.none` to keep only the structure, in a `PackedGraph<Key, Never>`.
        /// - Returns: The compact graph.
        /// - Throws: ``SerializationError`` if an edge leads to a vertex that is not in the list.
        @inlinable
        public func packed<Value: PackedGraphValue>(value: CostDefinition<Self, Value>) throws -> PackedGraph<VertexDescriptor, Value> {
            try packed(key: { $0 }, value: value)
        }
    }

    extension IncidenceGraph where Self: VertexListGraph & EdgeValuedGraph, VertexDescriptor: Hashable & LosslessStringConvertible, Payload: PackedGraphValue {
        /// Copies the graph and its edge values into a compact, read-only graph that you can write to a file or send somewhere else.
        ///
        /// ```swift
        /// let map = try roads.packed()  // from a WeightedGraph<String, UInt>
        /// try map.write(to: url)
        /// ```
        ///
        /// See ``packed(key:value:)`` for what the copy keeps.
        ///
        /// - Returns: The compact graph.
        /// - Throws: ``SerializationError`` if an edge leads to a vertex that is not in the list.
        @inlinable
        public func packed() throws -> PackedGraph<VertexDescriptor, Payload> {
            try packed(key: { $0 }, value: .value)
        }
    }

    /// The sections of a graph while it is being packed. ``PackedGraphSection`` describes them.
    @usableFromInline
    struct PackedGraphContents<Bits: FixedWidthInteger> {
        @usableFromInline var keys: [String] = []
        @usableFromInline var outgoingOffsets: [UInt32] = [0]
        @usableFromInline var sources: [UInt32] = []
        @usableFromInline var destinations: [UInt32] = []
        @usableFromInline var values: [Bits] = []

        @usableFromInline
        init() {}

        @usableFromInline
        func data(valueType: String) throws -> Data {
            guard keys.count < 1 << 32, sources.count < 1 << 32 else {
                throw SerializationError.invalidFormat("a packed graph holds fewer than \(UInt64(1) << 32) vertices and edges")
            }
            precondition(valueType.utf8.count <= 8 && valueType.allSatisfy(\.isASCII), "The type name '\(valueType)' does not fit")

            let keyOrder = try sortedKeys()
            let incoming = incomingRows()
            var keyOffsets: [UInt64] = [0]
            keyOffsets.reserveCapacity(keys.count + 1)
            for key in keys { keyOffsets.append(keyOffsets[keyOffsets.count - 1] + UInt64(key.utf8.count)) }

            // The header comes first, but it needs to know where the sections are. Leave room and fill it in at the end.
            var data = Data(count: PackedGraphStorage.headerSize)
            let numbers = 2 * outgoingOffsets.count + 3 * sources.count + keyOrder.count
            data.reserveCapacity(
                data.count + numbers * 4 + values.count * MemoryLayout<Bits>.size + keyOffsets.count * 8 + Int(keyOffsets[keys.count])
                    + PackedGraphSection.allCases.count * 8
            )
            var table: [UInt64] = []
            func add(_ append: (inout Data) -> Void) {
                data.append(contentsOf: repeatElement(0, count: (8 - data.count % 8) % 8))
                let start = data.count
                append(&data)
                table += [UInt64(start), UInt64(data.count - start)]
            }
            // The order of `PackedGraphSection`.
            add { $0.append(littleEndian: outgoingOffsets) }
            add { $0.append(littleEndian: sources) }
            add { $0.append(littleEndian: destinations) }
            add { $0.append(littleEndian: incoming.offsets) }
            add { $0.append(littleEndian: incoming.edges) }
            add { $0.append(littleEndian: values) }
            add { $0.append(littleEndian: keyOffsets) }
            add { data in for key in keys { data.append(contentsOf: key.utf8) } }
            add { $0.append(littleEndian: keyOrder) }

            var header = Data(PackedGraphStorage.signature)
            header.append(littleEndian: [PackedGraphStorage.version, UInt64(keys.count), UInt64(sources.count)])
            header.append(contentsOf: valueType.utf8)
            header.append(contentsOf: repeatElement(0, count: 8 - valueType.utf8.count))
            header.append(littleEndian: table)
            data.replaceSubrange(0 ..< header.count, with: header)
            return data
        }

        private func sortedKeys() throws -> [UInt32] {
            let order = keys.indices.sorted { keys[$0] < keys[$1] }
            for (first, second) in zip(order, order.dropFirst()) where keys[first] == keys[second] {
                throw SerializationError.invalidFormat("two vertices have the key '\(keys[first])'")
            }
            return order.map { UInt32($0) }
        }

        /// Groups the edges by destination. Edges with the same destination keep their order.
        private func incomingRows() -> (offsets: [UInt32], edges: [UInt32]) {
            var offsets = [UInt32](repeating: 0, count: keys.count + 1)
            for destination in destinations { offsets[Int(destination) + 1] += 1 }
            for vertex in keys.indices { offsets[vertex + 1] += offsets[vertex] }
            var next = offsets
            var edges = [UInt32](repeating: 0, count: destinations.count)
            for (edge, destination) in destinations.enumerated() {
                edges[Int(next[Int(destination)])] = UInt32(edge)
                next[Int(destination)] += 1
            }
            return (offsets, edges)
        }
    }

    extension Data {
        fileprivate mutating func append(littleEndian numbers: [some FixedWidthInteger]) {
            #if _endian(little)
                numbers.withUnsafeBytes { append(contentsOf: $0) }
            #else
                numbers.map(\.littleEndian).withUnsafeBytes { append(contentsOf: $0) }
            #endif
        }
    }
#endif
