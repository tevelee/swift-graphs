#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    /// A graph that stays in its file. Opening it takes a few milliseconds, even with ten million edges.
    ///
    /// Save a graph once, for example when you build your app. Then open the file wherever you need the graph:
    ///
    /// ```swift
    /// try roads.save(to: url)  // a WeightedGraph<String, UInt>
    ///
    /// let map = try FileGraph<String, UInt>(contentsOf: url)
    /// if let home = map.vertex(for: "Home"), let office = map.vertex(for: "Office") {
    ///     let route = map.shortestPath(from: home, to: office, weight: .value)
    ///     print(route?.vertices.map { map.key(of: $0) } ?? [])
    /// }
    /// ```
    ///
    /// The system loads the parts of the file that an algorithm reads, and can drop them again when memory runs low. Copies and tasks
    /// share them. A vertex is a position in the file, which is faster to work with than its key.
    ///
    /// You cannot change the graph. Saving another graph to the same place is safe while this one is open, because
    /// `save(to:)` replaces the file. Do not change the bytes of an open file in any other way.
    ///
    /// Opening checks the size of every part, but not what is in it. A read that finds damage stops the program.
    /// Call ``verify()`` first if you do not trust where the file came from.
    public struct FileGraph<Key: Hashable & LosslessStringConvertible, Value: FileGraphValue>: Sendable {
        @usableFromInline let storage: FileGraphStorage

        /// Opens a graph that `save(to:)` wrote.
        ///
        /// - Parameter url: The location of the file.
        /// - Throws: ``SerializationError`` if the file is not a saved graph, is incomplete, or has edge values of another type.
        ///   An error from Foundation if the file cannot be read.
        public init(contentsOf url: URL) throws {
            storage = try FileGraphStorage(contentsOf: url, valueType: Value.fileType, valueWidth: FileGraphStorage.width(of: Value.self))
        }
    }

    // MARK: - Vertices and edges

    extension FileGraph {
        /// A vertex, identified by its position in the file.
        public struct Vertex: Hashable, Comparable, Sendable, CustomStringConvertible {
            @usableFromInline let index: UInt32

            @inlinable
            init(_ position: Int) { index = UInt32(truncatingIfNeeded: position) }

            /// The position of the vertex in ``FileGraph/vertices()``, counted from zero.
            @inlinable public var position: Int { Int(index) }

            @inlinable
            public static func < (lhs: Self, rhs: Self) -> Bool { lhs.index < rhs.index }

            public var description: String { "v\(index)" }
        }

        /// An edge, identified by its position in the file.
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

            /// The position of the edge in ``FileGraph/edges()``, counted from zero.
            @inlinable public var position: Int { Int(index) }

            @inlinable
            public static func == (lhs: Self, rhs: Self) -> Bool { lhs.index == rhs.index }

            @inlinable
            public func hash(into hasher: inout Hasher) { hasher.combine(index) }

            public var description: String { "\(source) → \(destination)" }
        }

        /// The vertices, in the order of the graph that was saved.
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

        /// Edges that are next to each other in the file: all of them, or the ones that leave a vertex.
        public struct Edges: RandomAccessCollection, Sendable {
            @usableFromInline let storage: FileGraphStorage
            public let startIndex: Int
            public let endIndex: Int

            @inlinable
            init(storage: FileGraphStorage, range: Range<Int>) {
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
            @usableFromInline let storage: FileGraphStorage
            @usableFromInline let vertex: Vertex
            public let startIndex: Int
            public let endIndex: Int

            @inlinable
            init(storage: FileGraphStorage, vertex: Vertex, range: Range<Int>) {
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

    extension FileGraph {
        /// Returns the vertex with a key, or nil if there is none.
        ///
        /// - Complexity: O(log V) comparisons.
        public func vertex(for key: Key) -> Vertex? {
            storage.position(ofKey: key.description).map { Vertex($0) }
        }

        /// Returns the key of a vertex.
        ///
        /// - Precondition: The vertex belongs to this graph, and its key was saved as this type.
        public func key(of vertex: Vertex) -> Key {
            precondition(vertex.position < storage.vertexCount, "The vertex is not in the graph")
            guard let text = storage.key(at: vertex.position) else { preconditionFailure("The saved graph is damaged") }
            guard let key = Key(text) else { preconditionFailure("The key '\(text)' cannot be read as \(Key.self)") }
            return key
        }

        /// The value of an edge.
        ///
        /// - Precondition: The edge belongs to this graph.
        @inlinable
        public subscript(edge: Edge) -> Value {
            precondition(edge.position < storage.edgeCount, "The edge is not in the graph")
            guard Value.self != Never.self, let value = Value(fileBits: storage.bits(at: edge.position)) else {
                preconditionFailure("The file has no \(Value.self) for this edge")
            }
            return value
        }

        /// Reads the whole file and checks that every part fits together.
        ///
        /// A graph that passes can be used without surprises. A changed digit in a weight or a letter in a key can go unnoticed, because
        /// the result is another valid graph.
        ///
        /// - Throws: ``SerializationError`` that describes the first problem.
        /// - Complexity: O(V + E).
        public func verify() throws {
            try storage.verifyStructure()
            if Value.self != Never.self {
                for edge in 0 ..< storage.edgeCount where Value(fileBits: storage.bits(at: edge)) == nil {
                    throw SerializationError.invalidFormat("the value of edge \(edge) is not a \(Value.self)")
                }
            }
            try storage.verifyKeys { Key($0)?.description == $0 }
        }
    }

    // MARK: - Graph capabilities

    extension FileGraph: BidirectionalGraph, VertexListGraph, EdgeListGraph, EdgeLookupGraph, EdgeValuedGraph {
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

    extension FileGraph: CustomStringConvertible {
        /// The number of vertices and edges. The file can be too large to print.
        public var description: String { "\(vertexCount) vertices and \(edgeCount) edges in a file" }
    }
#endif
