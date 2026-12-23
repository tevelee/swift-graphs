#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Saves the graph in a file that a ``FileGraph`` opens instantly.
        ///
        /// ```swift
        /// try streets.save(to: url, key: { streets[$0].name }, value: .property(\.meters))
        /// let map = try FileGraph<String, Double>(contentsOf: url)
        /// ```
        ///
        /// The file replaces an existing one in a single step, so a failure leaves the old file as it was. It keeps the order of the
        /// vertices and edges. An undirected graph becomes a graph with an edge in both directions.
        ///
        /// - Parameters:
        ///   - url: The location of the file.
        ///   - key: The key that identifies a vertex, different for each one.
        ///   - value: The number to keep on each edge. Pass `.none` to keep only the structure, for a `FileGraph<Key, Never>`.
        /// - Throws: ``SerializationError`` if two vertices have the same key, or an edge leads to a vertex that is not in the list. An
        ///   error from Foundation if the file cannot be written.
        /// - Complexity: O(V log V + E). The whole file is in memory before it is written.
        @inlinable
        public func save<Key: Hashable & LosslessStringConvertible, Value: FileGraphValue>(
            to url: URL,
            key: (VertexDescriptor) throws -> Key,
            value: CostDefinition<Self, Value>
        ) throws {
            var contents = FileGraphContents<Value.FileBits>()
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
                    if Value.self != Never.self { contents.values.append(value.costToExplore(edge, self).fileBits) }
                }
                contents.outgoingOffsets.append(UInt32(truncatingIfNeeded: contents.sources.count))
            }
            try contents.write(to: url, valueType: Value.fileType)
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable & LosslessStringConvertible {
        /// Saves the graph in a file that a ``FileGraph`` opens instantly, with its vertices as the keys.
        ///
        /// See ``save(to:key:value:)`` for what the file keeps.
        ///
        /// - Parameters:
        ///   - url: The location of the file.
        ///   - value: The number to keep on each edge. Pass `.none` to keep only the structure, for a `FileGraph<Key, Never>`.
        /// - Throws: ``SerializationError`` if an edge leads to a vertex that is not in the list. An error from Foundation if the file
        ///   cannot be written.
        @inlinable
        public func save<Value: FileGraphValue>(to url: URL, value: CostDefinition<Self, Value>) throws {
            try save(to: url, key: { $0 }, value: value)
        }
    }

    extension IncidenceGraph where Self: VertexListGraph & EdgeValuedGraph, VertexDescriptor: Hashable & LosslessStringConvertible, Payload: FileGraphValue {
        /// Saves the graph and its edge values in a file that a ``FileGraph`` opens instantly.
        ///
        /// ```swift
        /// try roads.save(to: url)  // a WeightedGraph<String, UInt>
        /// let map = try FileGraph<String, UInt>(contentsOf: url)
        /// ```
        ///
        /// See ``save(to:key:value:)`` for what the file keeps.
        ///
        /// - Parameter url: The location of the file.
        /// - Throws: ``SerializationError`` if an edge leads to a vertex that is not in the list. An error from Foundation if the file
        ///   cannot be written.
        @inlinable
        public func save(to url: URL) throws {
            try save(to: url, key: { $0 }, value: .value)
        }
    }

    /// The sections of a file while it is being written. ``FileGraphSection`` describes them.
    @usableFromInline
    struct FileGraphContents<Bits: FixedWidthInteger> {
        @usableFromInline var keys: [String] = []
        @usableFromInline var outgoingOffsets: [UInt32] = [0]
        @usableFromInline var sources: [UInt32] = []
        @usableFromInline var destinations: [UInt32] = []
        @usableFromInline var values: [Bits] = []

        @usableFromInline
        init() {}

        @usableFromInline
        func write(to url: URL, valueType: String) throws {
            guard keys.count < 1 << 32, sources.count < 1 << 32 else {
                throw SerializationError.invalidFormat("a file holds fewer than \(UInt64(1) << 32) vertices and edges")
            }
            precondition(valueType.utf8.count <= 8 && valueType.allSatisfy(\.isASCII), "The type name '\(valueType)' does not fit")

            let keyOrder = try sortedKeys()
            let incoming = incomingRows()
            var keyOffsets: [UInt64] = [0]
            keyOffsets.reserveCapacity(keys.count + 1)
            for key in keys { keyOffsets.append(keyOffsets[keyOffsets.count - 1] + UInt64(key.utf8.count)) }

            var body = Data()
            var table: [UInt64] = []
            func add(_ append: (inout Data) -> Void) {
                body.append(contentsOf: repeatElement(0, count: (8 - body.count % 8) % 8))
                let start = body.count
                append(&body)
                table += [UInt64(FileGraphStorage.headerSize + start), UInt64(body.count - start)]
            }
            // The order of `FileGraphSection`.
            add { $0.append(littleEndian: outgoingOffsets) }
            add { $0.append(littleEndian: sources) }
            add { $0.append(littleEndian: destinations) }
            add { $0.append(littleEndian: incoming.offsets) }
            add { $0.append(littleEndian: incoming.edges) }
            add { $0.append(littleEndian: values) }
            add { $0.append(littleEndian: keyOffsets) }
            add { data in for key in keys { data.append(contentsOf: key.utf8) } }
            add { $0.append(littleEndian: keyOrder) }

            var file = Data(FileGraphStorage.signature)
            file.append(littleEndian: [FileGraphStorage.version, UInt64(keys.count), UInt64(sources.count)])
            file.append(contentsOf: valueType.utf8)
            file.append(contentsOf: repeatElement(0, count: 8 - valueType.utf8.count))
            file.append(littleEndian: table)
            file.append(body)
            try file.write(to: url, options: .atomic)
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
