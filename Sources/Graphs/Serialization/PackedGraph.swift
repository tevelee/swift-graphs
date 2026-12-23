#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    /// A compact, read-only graph that works directly on its bytes, in a file or in memory.
    ///
    /// Pack a graph once, for example when you build your app, and open it wherever you need it. Opening a file takes a few
    /// milliseconds, even with ten million edges:
    ///
    /// ```swift
    /// try roads.packed().write(to: url)  // a WeightedGraph<String, UInt>
    ///
    /// let map = try PackedGraph<String, UInt>(contentsOf: url)
    /// if let home = map.vertex(for: "Home"), let office = map.vertex(for: "Office") {
    ///     let route = map.shortestPath(from: home, to: office, weight: .value)
    ///     print(route?.vertices.map { map.key(of: $0) } ?? [])
    /// }
    /// ```
    ///
    /// The bytes can come from anywhere, such as a download:
    ///
    /// ```swift
    /// let (data, _) = try await URLSession.shared.data(from: server)
    /// let map = try PackedGraph<String, UInt>(data)
    /// ```
    ///
    /// The system loads the parts of a file that an algorithm reads, and can drop them again when memory runs low. Copies and tasks
    /// share the bytes. A vertex is a position in the graph, which is faster to work with than its key.
    ///
    /// You cannot change the graph. Writing another graph to the same file is safe while this one is open, because ``write(to:)``
    /// replaces the file. Do not change the bytes of an open file in any other way.
    ///
    /// Opening checks the size of every part, but not what is in it. A read that finds damage stops the program.
    /// Call ``verify()`` first if you do not trust where the bytes came from.
    public struct PackedGraph<Key: Hashable & LosslessStringConvertible, Value: PackedGraphValue>: Sendable {
        @usableFromInline let storage: PackedGraphStorage

        /// Creates a graph from the ``data`` of another one.
        ///
        /// The graph shares the bytes with `data` where it can. A slice can need a copy, because the bytes have to start at a multiple of
        /// eight in memory. Some versions of Swift on Linux always copy. For a file, prefer ``init(contentsOf:)``.
        ///
        /// - Parameter data: The bytes.
        /// - Throws: ``SerializationError`` if the data is not a packed graph, is incomplete, or has edge values of another type.
        public init(_ data: Data) throws {
            storage = try PackedGraphStorage(data as NSData, valueType: Value.packedType, valueWidth: PackedGraphStorage.width(of: Value.self))
        }

        /// Opens a file that ``write(to:)`` created, without reading all of it.
        ///
        /// - Parameter url: The location of the file.
        /// - Throws: ``SerializationError`` if the file is not a packed graph, is incomplete, or has edge values of another type.
        ///   An error from Foundation if the file cannot be read.
        public init(contentsOf url: URL) throws {
            storage = try PackedGraphStorage(contentsOf: url, valueType: Value.packedType, valueWidth: PackedGraphStorage.width(of: Value.self))
        }

        /// The bytes of the graph. Store or send them, and create an equal graph from them with ``init(_:)``.
        public var data: Data { storage.data as Data }

        /// Writes the graph to a file for ``init(contentsOf:)``.
        ///
        /// The file replaces an existing one in a single step, so a failure leaves the old file as it was.
        ///
        /// - Parameter url: The location of the file.
        /// - Throws: An error from Foundation if the file cannot be written.
        public func write(to url: URL) throws { try storage.data.write(to: url, options: .atomic) }
    }

    // MARK: - Vertices and edges

    extension PackedGraph {
        /// A vertex, identified by its position in the graph.
        public struct Vertex: Hashable, Comparable, Sendable, CustomStringConvertible {
            @usableFromInline let index: UInt32

            @inlinable
            init(_ position: Int) { index = UInt32(truncatingIfNeeded: position) }

            /// The position of the vertex in ``PackedGraph/vertices()``, counted from zero.
            @inlinable public var position: Int { Int(index) }

            @inlinable
            public static func < (lhs: Self, rhs: Self) -> Bool { lhs.index < rhs.index }

            public var description: String { "v\(index)" }
        }

        /// An edge, identified by its position in the graph.
        public struct Edge: EdgeProtocol, Hashable, Sendable, CustomStringConvertible {
            /// The vertex the edge leaves.
            public let source: Vertex
            /// The vertex the edge enters.
            public let destination: Vertex
            @usableFromInline let index: UInt32

            @inlinable
            init(source: Vertex, destination: Vertex, position: Int) {
                self.source = source
                self.destination = destination
                index = UInt32(truncatingIfNeeded: position)
            }

            /// The position of the edge in ``PackedGraph/edges()``, counted from zero.
            @inlinable public var position: Int { Int(index) }

            @inlinable
            public static func == (lhs: Self, rhs: Self) -> Bool { lhs.index == rhs.index }

            @inlinable
            public func hash(into hasher: inout Hasher) { hasher.combine(index) }

            public var description: String { "\(source) → \(destination)" }
        }

        /// The vertices, in the order of the graph that was packed.
        public struct Vertices: RandomAccessCollection, Sendable {
            public let endIndex: Int
            @inlinable public var startIndex: Int { 0 }

            @inlinable
            init(count: Int) { endIndex = count }

            @inlinable
            public subscript(position: Int) -> Vertex {
                precondition(position >= 0 && position < endIndex, "Index out of range")
                return Vertex(position)
            }
        }

        /// Edges that are next to each other in the bytes: all of them, or the ones that leave a vertex.
        public struct Edges: RandomAccessCollection, Sendable {
            @usableFromInline let storage: PackedGraphStorage
            public let startIndex: Int
            public let endIndex: Int

            @inlinable
            init(storage: PackedGraphStorage, range: Range<Int>) {
                self.storage = storage
                startIndex = range.lowerBound
                endIndex = range.upperBound
            }

            @inlinable
            public subscript(position: Int) -> Edge {
                precondition(position >= startIndex && position < endIndex, "Index out of range")
                return Edge(
                    source: Vertex(storage.vertex(in: .sources, at: position)),
                    destination: Vertex(storage.vertex(in: .destinations, at: position)),
                    position: position
                )
            }
        }

        /// The edges that enter a vertex.
        public struct IncomingEdges: RandomAccessCollection, Sendable {
            @usableFromInline let storage: PackedGraphStorage
            @usableFromInline let vertex: Vertex
            public let startIndex: Int
            public let endIndex: Int

            @inlinable
            init(storage: PackedGraphStorage, vertex: Vertex, range: Range<Int>) {
                self.storage = storage
                self.vertex = vertex
                startIndex = range.lowerBound
                endIndex = range.upperBound
            }

            @inlinable
            public subscript(position: Int) -> Edge {
                precondition(position >= startIndex && position < endIndex, "Index out of range")
                let edge = storage.incomingEdge(at: position)
                return Edge(source: Vertex(storage.vertex(in: .sources, at: edge)), destination: vertex, position: edge)
            }
        }
    }

    // MARK: - Keys and values

    extension PackedGraph {
        /// Returns the vertex with a key, or nil if there is none.
        ///
        /// - Complexity: O(log V) comparisons.
        public func vertex(for key: Key) -> Vertex? {
            storage.position(ofKey: key.description).map { Vertex($0) }
        }

        /// Returns the key of a vertex.
        ///
        /// - Precondition: The vertex belongs to this graph, and its key was packed as this type.
        public func key(of vertex: Vertex) -> Key {
            precondition(vertex.position < storage.vertexCount, "The vertex is not in the graph")
            guard let text = storage.key(at: vertex.position) else { preconditionFailure("The packed graph is damaged") }
            guard let key = Key(text) else { preconditionFailure("The key '\(text)' cannot be read as \(Key.self)") }
            return key
        }

        /// The value of an edge.
        ///
        /// - Precondition: The edge belongs to this graph.
        @inlinable
        public subscript(edge: Edge) -> Value {
            precondition(edge.position < storage.edgeCount, "The edge is not in the graph")
            guard Value.self != Never.self, let value = Value(packedBits: storage.bits(at: edge.position)) else {
                preconditionFailure("The packed graph has no \(Value.self) for this edge")
            }
            return value
        }

        /// Reads the whole graph and checks that every part fits together.
        ///
        /// A graph that passes can be used without surprises. A changed digit in a weight or a letter in a key can go unnoticed, because
        /// the result is another valid graph.
        ///
        /// - Throws: ``SerializationError`` that describes the first problem.
        /// - Complexity: O(V + E).
        public func verify() throws {
            try storage.verifyStructure()
            if Value.self != Never.self {
                for edge in 0 ..< storage.edgeCount where Value(packedBits: storage.bits(at: edge)) == nil {
                    throw SerializationError.invalidFormat("the value of edge \(edge) is not a \(Value.self)")
                }
            }
            try storage.verifyKeys { Key($0)?.description == $0 }
        }
    }

    // MARK: - Graph capabilities

    extension PackedGraph: BidirectionalGraph, VertexListGraph, EdgeListGraph, EdgeLookupGraph, EdgeValuedGraph {
        public typealias VertexDescriptor = Vertex
        public typealias EdgeDescriptor = Edge
        public typealias OutgoingEdges = Edges
        public typealias Payload = Value

        @inlinable
        public func vertices() -> Vertices { Vertices(count: storage.vertexCount) }

        /// Returns every edge, grouped by source in vertex order.
        @inlinable
        public func edges() -> Edges { Edges(storage: storage, range: 0 ..< storage.edgeCount) }

        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> Edges {
            Edges(storage: storage, range: storage.row(of: vertex.position, in: .outgoingOffsets))
        }

        @inlinable
        public func incomingEdges(of vertex: Vertex) -> IncomingEdges {
            IncomingEdges(storage: storage, vertex: vertex, range: storage.row(of: vertex.position, in: .incomingOffsets))
        }

        @inlinable
        public func source(of edge: Edge) -> Vertex? { edge.source }

        @inlinable
        public func destination(of edge: Edge) -> Vertex? { edge.destination }
    }

    extension PackedGraph: CustomStringConvertible {
        /// The number of vertices and edges. The graph can be too large to print.
        public var description: String { "\(vertexCount) vertices and \(edgeCount) edges" }
    }
#endif
