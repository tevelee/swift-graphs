import OrderedCollections

/// A graph where vertices and edges directly contain their data.
///
/// Unlike `AdjacencyList` which uses storage descriptors and property maps,
/// `InlineGraph` uses vertex and edge types directly as both descriptors and data.
///
/// Equal edge values repeat in iteration but share one descriptor. Removing a descriptor
/// removes every equal occurrence, and a property map has one entry for all of them.
/// Include a unique identifier in an edge value or use `AdjacencyList` or `KeyedGraph`
/// to address individual parallel edges.
///
/// For simple graphs with `SimpleEdge`, use the convenience initializer:
///
/// ```swift
/// var graph = InlineGraph<String, SimpleEdge<String>>()
/// graph.addEdge(from: "A", to: "B")
/// ```
///
/// For custom edge types with additional properties:
///
/// ```swift
/// struct WeightedEdge: EdgeProtocol {
///     let source: String
///     let destination: String
///     let weight: Double
/// }
/// var graph = InlineGraph<String, WeightedEdge>()
/// graph.addEdge(WeightedEdge(source: "A", destination: "B", weight: 2.5))
/// ```
public struct InlineGraph<Vertex: Hashable, Edge: EdgeProtocol<Vertex>> where Edge.Vertex == Vertex {
    /// Internal storage: maps each vertex to its outgoing edges
    @usableFromInline
    var adjacency: OrderedDictionary<Vertex, [Edge]>

    /// Creates an empty inline graph.
    @inlinable
    public init() {
        self.adjacency = OrderedDictionary()
    }

    /// Creates an inline graph from a sequence of edges.
    ///
    /// All vertices referenced by the edges are automatically added to the graph.
    ///
    /// - Parameter edges: A sequence of edges to initialize the graph
    @inlinable
    public init<Edges: Sequence<Edge>>(edges: Edges) {
        self.init()
        for edge in edges { appendEdge(edge) }
    }

    /// Creates an inline graph from edges, keeping vertices that no edge touches.
    ///
    /// The listed vertices come first. Missing endpoints follow in encounter order.
    ///
    /// - Parameters:
    ///   - vertices: Vertices to add before the edges. A repeated vertex counts once.
    ///   - edges: The edges of the graph.
    @inlinable
    public init(vertices: some Sequence<Vertex>, edges: some Sequence<Edge>) {
        self.init()
        registerVertices(vertices)
        for edge in edges { appendEdge(edge) }
    }

    @inlinable
    mutating func registerVertices(_ vertices: some Sequence<Vertex>) {
        // New graphs own their storage. Register each source in one lookup
        // without replacing the first representative of an equal key.
        for vertex in vertices {
            adjacency.updateValue(forKey: vertex, default: []) { _ in }
        }
    }

    @inlinable
    mutating func appendEdge(_ edge: Edge) {
        adjacency.updateValue(forKey: edge.source, default: []) { $0.append(edge) }
        // Insert a missing sink in one lookup and leave any existing row intact.
        adjacency.updateValue(forKey: edge.destination, default: []) { _ in }
    }
}

extension InlineGraph: EdgeMutableGraph where Edge == SimpleEdge<Vertex> {
    /// Adds an edge from source to destination (convenience for SimpleEdge).
    ///
    /// This method automatically creates a SimpleEdge and adds it to the graph.
    /// Both vertices are automatically added if they don't exist.
    ///
    /// - Parameters:
    ///   - source: The source vertex
    ///   - destination: The destination vertex
    /// - Returns: The created edge
    @_disfavoredOverload
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Vertex, to destination: Vertex) -> SimpleEdge<Vertex>? {
        let edge = SimpleEdge(source: source, destination: destination)
        return addEdge(edge)
    }
}

// public struct Empty: Hashable {
//    public init() {}
// }
//
// extension InlineGraph: VertexMutableGraph where Vertex == Empty {
//    mutating public func addVertex() -> Empty {
//        Empty()
//    }
// }

extension InlineGraph {
    /// Adds an edge to the graph.
    ///
    /// Missing endpoints are added in source, then destination order. Each call
    /// appends an occurrence, even if the same edge was already inserted.
    /// Only removing or looking up an edge by value requires `Edge: Equatable`.
    ///
    /// - Parameter edge: The edge to add
    /// - Returns: The edge descriptor (the edge itself)
    @discardableResult
    @inlinable
    public mutating func addEdge(_ edge: Edge) -> Edge {
        appendEdge(edge)
        return edge
    }
}

extension InlineGraph where Edge: Equatable {
    #if swift(>=6.2)
        /// Removes every occurrence of this edge descriptor from the graph.
        ///
        /// - Parameter edge: The edge to remove
        @inlinable
        public mutating func remove(edge: consuming Edge) {
            guard let index = adjacency.index(forKey: edge.source) else { return }
            Self.removeEdges(from: &adjacency.values[index]) { $0 == edge }
        }
    #else
        /// Removes every occurrence of this edge descriptor from the graph.
        ///
        /// - Parameter edge: The edge to remove
        @inlinable
        public mutating func remove(edge: Edge) {
            guard let index = adjacency.index(forKey: edge.source) else { return }
            Self.removeEdges(from: &adjacency.values[index]) { $0 == edge }
        }
    #endif
}

extension InlineGraph where Edge == SimpleEdge<Vertex> {
    /// Creates an empty inline graph with `SimpleEdge` as the edge type.
    ///
    /// Use `_` to infer the edge type from the vertex type.
    ///
    /// ```swift
    /// var graph = InlineGraph<String, _>()
    /// graph.addEdge(from: "A", to: "B")
    /// ```
    @inlinable
    public init() {
        self.adjacency = OrderedDictionary()
    }

    /// Creates an inline graph with simple edges from a list of vertex pairs.
    ///
    /// This convenience initializer allows you to create a graph from edge pairs:
    ///
    /// ```swift
    /// let graph = InlineGraph(edges: [
    ///     ("A", "B"),
    ///     ("B", "C")
    /// ])
    /// ```
    ///
    /// - Parameter edges: An array of (source, destination) tuples
    @inlinable
    public init(edges: [(source: Vertex, destination: Vertex)]) {
        self.init()
        for pair in edges { addEdge(from: pair.source, to: pair.destination) }
    }

    /// Reads a sequence of directed pairs once, adding vertices in encounter order.
    ///
    /// ```swift
    /// let line = InlineGraph(edges: zip(0 ..< 3, 1 ... 3))
    /// ```
    @_disfavoredOverload  // Keep the labeled array initializer unambiguous for literals.
    @inlinable
    public init(edges: some Sequence<(Vertex, Vertex)>) {
        self.init(vertices: EmptyCollection<Vertex>(), edges: edges)
    }

    /// Creates a graph from a vertex listing and an array of directed pairs.
    ///
    /// The graph’s vertex type supplies the type of both endpoints in a literal,
    /// including when a vertex is itself optional. Listed vertices come first.
    ///
    /// ```swift
    /// let graph = InlineGraph<Int?, SimpleEdge<Int?>>(vertices: [3, nil], edges: [(nil, 1), (1, 2)])
    /// ```
    @_disfavoredOverload  // Keep the edge initializer unambiguous for an empty array.
    @inlinable
    public init(vertices: some Sequence<Vertex>, edges: [(Vertex, Vertex)]) {
        self.init(vertices: vertices, edges: edges.lazy)
    }

    /// Creates an inline graph from vertex pairs, keeping vertices that no pair mentions.
    ///
    /// ```swift
    /// let ferries = InlineGraph(vertices: ["Island"], edges: [("A", "B"), ("B", "C")])
    /// ```
    ///
    /// The listed vertices come first. Missing endpoints follow in encounter order.
    ///
    /// - Parameters:
    ///   - vertices: Vertices to add before the edges. A repeated vertex counts once.
    ///   - edges: The source and destination of each directed edge.
    @_disfavoredOverload  // An empty literal fits both initializers. Prefer the one that takes edges.
    @inlinable
    public init(vertices: some Sequence<Vertex>, edges: some Sequence<(Vertex, Vertex)>) {
        self.init()
        registerVertices(vertices)
        for (source, destination) in edges { addEdge(from: source, to: destination) }
    }

    /// Builds a directed graph from vertices and their outgoing neighbors.
    ///
    /// Each distinct input vertex is queried once in its original order, including isolated vertices.
    /// Neighbors appearing only as destinations are appended as sinks. Parallel edges and neighbor order are preserved.
    @inlinable
    public init<Vertices: Sequence, Neighbors: Sequence>(
        vertices: Vertices,
        neighbors: (Vertices.Element) throws -> Neighbors
    ) rethrows where Vertices.Element == Vertex, Neighbors.Element == Vertex {
        self.init()
        registerVertices(vertices)
        // New sinks append after the original rows. Keep only the initial
        // index range so inserting a sink does not copy the keys.
        for index in 0 ..< adjacency.count {
            let source = adjacency.keys[index]
            let destinations = try neighbors(source)
            var edges: [Edge] = []
            edges.reserveCapacity(destinations.underestimatedCount)
            for destination in destinations {
                adjacency.updateValue(forKey: destination, default: []) { _ in }
                edges.append(SimpleEdge(source: source, destination: destination))
            }
            adjacency.values[index] = edges
        }
    }

    /// Adds an edge from source to destination (convenience for SimpleEdge).
    ///
    /// This method automatically creates a SimpleEdge and adds it to the graph.
    /// Both vertices are automatically added if they don't exist.
    ///
    /// - Parameters:
    ///   - source: The source vertex
    ///   - destination: The destination vertex
    /// - Returns: The created edge
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Vertex, to destination: Vertex) -> SimpleEdge<Vertex> {
        let edge = SimpleEdge(source: source, destination: destination)
        return addEdge(edge)
    }
}

extension InlineGraph: Graph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = Edge
}

extension InlineGraph: IncidenceGraph {
    public typealias OutgoingEdges = [Edge]

    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> [Edge] {
        adjacency[vertex] ?? []
    }

    @inlinable
    public func source(of edge: Edge) -> Vertex? {
        edge.source
    }

    @inlinable
    public func destination(of edge: Edge) -> Vertex? {
        edge.destination
    }

    @inlinable
    public func outDegree(of vertex: Vertex) -> Int {
        adjacency[vertex]?.count ?? 0
    }
}

extension InlineGraph: VertexListGraph {
    @inlinable
    public func vertices() -> UniqueElements<Vertex> {
        UniqueElements(adjacency.keys)
    }

    @inlinable
    public var vertexCount: Int {
        adjacency.count
    }
}

extension InlineGraph: EdgeListGraph {
    public typealias Edges = [Edge]

    @inlinable
    public func edges() -> [Edge] {
        adjacency.values.flatMap { $0 }
    }

    @inlinable
    public var edgeCount: Int {
        adjacency.values.reduce(0) { $0 + $1.count }
    }
}

extension InlineGraph {
    @inlinable
    static func removeEdges(from row: inout [Edge], where matches: (Edge) -> Bool) {
        guard !row.isEmpty else { return }
        if row.count == 1 {
            if matches(row[0]) { row = [] }
            return
        }
        row.removeAll(where: matches)
        // Removing the final occurrence should release the backing buffer.
        if row.isEmpty { row = [] }
    }

    /// Adds a specific vertex to the graph.
    ///
    /// If the vertex already exists, this operation has no effect.
    ///
    /// - Parameter vertex: The vertex to add
    /// - Returns: The vertex descriptor (the vertex itself)
    @discardableResult
    @inlinable
    public mutating func addVertex(_ vertex: Vertex) -> Vertex {
        if adjacency[vertex] == nil {
            adjacency[vertex] = []
        }
        return vertex
    }

    #if swift(>=6.2)
        /// Removes a vertex from the graph.
        ///
        /// This also removes all edges to and from this vertex.
        ///
        /// - Parameter vertex: The vertex to remove
        @inlinable
        public mutating func remove(vertex: consuming Vertex) {
            guard adjacency.removeValue(forKey: vertex) != nil else { return }
            for index in adjacency.values.indices {
                Self.removeEdges(from: &adjacency.values[index]) { $0.destination == vertex }
            }
        }
    #else
        /// Removes a vertex from the graph.
        ///
        /// This also removes all edges to and from this vertex.
        ///
        /// - Parameter vertex: The vertex to remove
        @inlinable
        public mutating func remove(vertex: Vertex) {
            guard adjacency.removeValue(forKey: vertex) != nil else { return }
            for index in adjacency.values.indices {
                Self.removeEdges(from: &adjacency.values[index]) { $0.destination == vertex }
            }
        }
    #endif
}

extension InlineGraph: AdjacencyGraph {
    /// The destinations of the outgoing edges.
    public typealias AdjacentVertices = LazyMapSequence<[Edge], Vertex>

    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> LazyMapSequence<[Edge], Vertex> {
        outgoingEdges(of: vertex).lazy.map(\.destination)
    }
}

/// Looks up an edge by scanning the edges that leave its source.
extension InlineGraph: EdgeLookupGraph {}

extension InlineGraph {
    /// Returns whether the graph has the vertex.
    /// - Complexity: O(1) on average.
    @inlinable
    public func contains(vertex: Vertex) -> Bool {
        adjacency[vertex] != nil
    }
}

extension InlineGraph where Edge: Equatable {
    /// Returns whether the graph has an equal edge.
    /// - Complexity: O(out-degree of the source) on average.
    @inlinable
    public func contains(edge: Edge) -> Bool {
        outgoingEdges(of: edge.source).contains(edge)
    }
}

extension InlineGraph: Sendable where Vertex: Sendable, Edge: Sendable {}

// MARK: - Coding

extension InlineGraph {
    private enum CodingKeys: String, CodingKey { case vertices, edges }
}

extension InlineGraph: Encodable where Vertex: Encodable, Edge: Encodable {
    /// Encodes every vertex, including isolated ones, then every edge with all its fields.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Array(adjacency.keys), forKey: .vertices)
        try container.encode(edges(), forKey: .edges)
    }
}

extension InlineGraph: Decodable where Vertex: Decodable, Edge: Decodable {
    /// Decodes a graph in its saved order, rejecting repeated vertices and edges whose endpoints are missing.
    public init(from decoder: any Decoder) throws {
        self.init(edges: EmptyCollection<Edge>())
        let container = try decoder.container(keyedBy: CodingKeys.self)
        for vertex in try container.decode([Vertex].self, forKey: .vertices) {
            guard adjacency.updateValue([], forKey: vertex) == nil else {
                throw DecodingError.dataCorruptedError(forKey: .vertices, in: container, debugDescription: "Repeated vertex \(vertex)")
            }
        }
        for edge in try container.decode([Edge].self, forKey: .edges) {
            guard let row = adjacency.index(forKey: edge.source), adjacency[edge.destination] != nil else {
                throw DecodingError.dataCorruptedError(
                    forKey: .edges,
                    in: container,
                    debugDescription: "The edge from \(edge.source) to \(edge.destination) references a missing vertex"
                )
            }
            adjacency.values[row].append(edge)
        }
    }
}
