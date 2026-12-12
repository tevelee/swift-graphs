import OrderedCollections

/// A directed graph whose vertices are the caller's own keys, with a value stored on every vertex and edge.
///
/// Use this type when an application already has identifiers, such as module names or database keys,
/// and the data attached to them changes over time. Updating a value leaves the graph structure alone,
/// because only the key identifies a vertex.
///
/// ```swift
/// var modules = KeyedGraph<String, Module, Dependency>()
/// modules["App"] = Module(version: 1)
/// modules["Core"] = Module(version: 4)
/// modules.addEdge(from: "App", to: "Core", value: Dependency(kind: .build))
///
/// modules["Core"]?.version = 5
/// let affected = modules.reversed().reachableVertices(from: "Core")
/// ```
///
/// Edges are stored with both endpoints, so the graph can be followed backward. Parallel edges are
/// distinct and keep separate values. Vertices and the edges of each vertex keep their insertion order.
///
/// Use saved paths with the graph that produced them. Removing an edge invalidates its descriptor.
/// Adding edges or changing costs can change the shortest path even when every saved edge is still live.
///
/// - Complexity: Adding a vertex or an edge takes constant time on average. Removing an edge is linear in the
///   degrees of its endpoints. Removing a vertex is linear in the vertex count plus the degrees of its neighbors.
public struct KeyedGraph<Key: Hashable, VertexValue, EdgeValue> {
    @usableFromInline
    struct Vertex {
        @usableFromInline var value: VertexValue
        @usableFromInline var outgoing: [KeyedEdge<Key>] = []
        @usableFromInline var incoming: [KeyedEdge<Key>] = []

        @usableFromInline
        init(value: VertexValue) {
            self.value = value
        }
    }

    @usableFromInline var storage: OrderedDictionary<Key, Vertex> = [:]
    @usableFromInline var edgeValues: [KeyedEdge<Key>: EdgeValue] = [:]
    // Never reused, so a removed edge cannot come back as another one.
    @usableFromInline var nextEdgeID = 0

    /// Creates an empty graph.
    @inlinable
    public init() {}

    /// Creates a graph with one vertex per value and no edges.
    ///
    /// - Parameters:
    ///   - values: The values to store, in vertex order.
    ///   - key: Returns the key that identifies a value. A later value replaces an earlier one with the same key.
    @inlinable
    public init(vertices values: some Sequence<VertexValue>, key: (VertexValue) throws -> Key) rethrows {
        for value in values { self[try key(value)] = value }
    }
}

/// Identifies one edge of a ``KeyedGraph``.
///
/// Parallel edges have equal endpoints and remain distinct. A descriptor stays valid until its edge is removed.
public struct KeyedEdge<Key: Hashable>: EdgeProtocol, Hashable {
    /// The key of the vertex the edge leaves.
    public let source: Key
    /// The key of the vertex the edge enters.
    public let destination: Key
    @usableFromInline let id: Int

    @usableFromInline
    init(source: Key, destination: Key, id: Int) {
        self.source = source
        self.destination = destination
        self.id = id
    }

    /// Hashes the identity of the edge within its graph.
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension KeyedEdge: Sendable where Key: Sendable {}
extension KeyedGraph.Vertex: Sendable where Key: Sendable, VertexValue: Sendable {}
extension KeyedGraph: Sendable where Key: Sendable, VertexValue: Sendable, EdgeValue: Sendable {}

// MARK: - Values

extension KeyedGraph {
    /// The value stored for a key, or `nil` when the graph has no such vertex.
    ///
    /// Assigning a value adds the vertex or replaces its value and keeps its edges.
    /// Assigning `nil` removes the vertex together with every edge that touches it.
    @inlinable
    public subscript(key: Key) -> VertexValue? {
        get { storage[key]?.value }
        set {
            guard let newValue else { return remove(vertex: key) }
            if storage[key] == nil {
                storage[key] = Vertex(value: newValue)
            } else {
                storage[key]?.value = newValue
            }
        }
    }

    /// The value stored on an edge.
    ///
    /// - Precondition: The edge belongs to the graph. Use ``contains(edge:)`` for a descriptor whose edge may have been removed.
    @inlinable
    public subscript(edge: KeyedEdge<Key>) -> EdgeValue {
        get {
            guard let value = edgeValues[edge] else { preconditionFailure("The edge is not in the graph") }
            return value
        }
        set {
            precondition(edgeValues[edge] != nil, "The edge is not in the graph")
            edgeValues[edge] = newValue
        }
    }

    /// Returns whether the graph has a vertex with the given key.
    @inlinable
    public func contains(vertex key: Key) -> Bool {
        storage[key] != nil
    }

    /// Returns whether the edge is still in the graph.
    @inlinable
    public func contains(edge: KeyedEdge<Key>) -> Bool {
        edgeValues[edge] != nil
    }
}

// MARK: - Structure

extension KeyedGraph {
    /// Adds an edge between two existing vertices, alongside any edge that already connects them.
    ///
    /// - Returns: The new edge, or `nil` when either vertex is missing.
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Key, to destination: Key, value: EdgeValue) -> KeyedEdge<Key>? {
        guard contains(vertex: source), contains(vertex: destination) else { return nil }
        let edge = KeyedEdge(source: source, destination: destination, id: nextEdgeID)
        nextEdgeID += 1
        storage[source]?.outgoing.append(edge)
        storage[destination]?.incoming.append(edge)
        edgeValues[edge] = value
        return edge
    }

    /// Removes an edge and its value. An edge that is not in the graph is ignored.
    @inlinable
    public mutating func remove(edge: KeyedEdge<Key>) {
        guard edgeValues.removeValue(forKey: edge) != nil else { return }
        storage[edge.source]?.outgoing.removeAll { $0 == edge }
        storage[edge.destination]?.incoming.removeAll { $0 == edge }
    }

    /// Removes a vertex, its value, and every edge that touches it. A key that is not in the graph is ignored.
    @inlinable
    public mutating func remove(vertex key: Key) {
        guard let vertex = storage.removeValue(forKey: key) else { return }
        for edge in vertex.outgoing {
            edgeValues[edge] = nil
            storage[edge.destination]?.incoming.removeAll { $0 == edge }
        }
        for edge in vertex.incoming {
            edgeValues[edge] = nil
            storage[edge.source]?.outgoing.removeAll { $0 == edge }
        }
    }

    /// Returns every edge from one vertex to another, in insertion order.
    @inlinable
    public func edges(from source: Key, to destination: Key) -> [KeyedEdge<Key>] {
        outgoingEdges(of: source).filter { $0.destination == destination }
    }
}

// MARK: - Graph capabilities

extension KeyedGraph: Graph {
    /// Vertices are identified by the caller's keys.
    public typealias VertexDescriptor = Key
    /// Edges are identified by their endpoints and an identity that separates parallel edges.
    public typealias EdgeDescriptor = KeyedEdge<Key>
}

extension KeyedGraph: IncidenceGraph {
    /// Returns the edges leaving a vertex, or an empty array when the vertex is missing.
    @inlinable
    public func outgoingEdges(of vertex: Key) -> [KeyedEdge<Key>] {
        storage[vertex]?.outgoing ?? []
    }

    /// Returns the source key, or `nil` for a removed edge. The descriptor retains its original source.
    @inlinable
    public func source(of edge: KeyedEdge<Key>) -> Key? {
        contains(edge: edge) ? edge.source : nil
    }

    /// Returns the destination key, or `nil` for a removed edge. The descriptor retains its original destination.
    @inlinable
    public func destination(of edge: KeyedEdge<Key>) -> Key? {
        contains(edge: edge) ? edge.destination : nil
    }

    /// Returns the number of edges leaving a vertex.
    @inlinable
    public func outDegree(of vertex: Key) -> Int {
        storage[vertex]?.outgoing.count ?? 0
    }
}

extension KeyedGraph: BidirectionalGraph {
    /// Returns the edges entering a vertex, or an empty array when the vertex is missing.
    @inlinable
    public func incomingEdges(of vertex: Key) -> [KeyedEdge<Key>] {
        storage[vertex]?.incoming ?? []
    }

    /// Returns the number of edges entering a vertex.
    @inlinable
    public func inDegree(of vertex: Key) -> Int {
        storage[vertex]?.incoming.count ?? 0
    }
}

extension KeyedGraph: VertexListGraph {
    /// Returns the keys in insertion order.
    @inlinable
    public func vertices() -> OrderedSet<Key> {
        storage.keys
    }

    /// The number of vertices.
    @inlinable
    public var vertexCount: Int {
        storage.count
    }
}

extension KeyedGraph: EdgeListGraph {
    /// Returns every edge, grouped by source in vertex order.
    /// - Complexity: O(V + E).
    @inlinable
    public func edges() -> [KeyedEdge<Key>] {
        storage.values.flatMap(\.outgoing)
    }

    /// The number of edges.
    @inlinable
    public var edgeCount: Int {
        edgeValues.count
    }
}

extension KeyedGraph: AdjacencyGraph {}

extension KeyedGraph: EdgeLookupGraph {
    /// Returns the earliest added edge between two vertices, or `nil` when none connects them.
    @inlinable
    public func edge(from source: Key, to destination: Key) -> KeyedEdge<Key>? {
        outgoingEdges(of: source).first { $0.destination == destination }
    }
}

extension CostDefinition {
    /// Reads the cost of an edge from the value stored on it in a ``KeyedGraph``.
    ///
    /// ```swift
    /// routes.shortestPath(from: "Oslo", to: "Bergen", using: .dijkstra(weight: .nonnegative(.value(\.minutes))))
    /// ```
    @inlinable
    public static func value<Key, VertexValue, EdgeValue>(_ extract: @escaping (EdgeValue) -> Cost) -> Self
    where Graph == KeyedGraph<Key, VertexValue, EdgeValue> {
        .init { edge, graph in extract(graph[edge]) }
    }
}

// MARK: - Coding

extension KeyedGraph {
    private enum CodingKeys: String, CodingKey { case vertices, edges }
    private enum VertexKeys: String, CodingKey { case key, value }
    private enum EdgeKeys: String, CodingKey { case source, destination, value }
}

extension KeyedGraph: Encodable where Key: Encodable, VertexValue: Encodable, EdgeValue: Encodable {
    /// Encodes live vertices and edges in insertion order, preserving both incoming and outgoing order on decoding.
    /// Decoded edges receive fresh descriptors. Sorting live edges by insertion takes O(E log E) time.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        var vertexList = container.nestedUnkeyedContainer(forKey: .vertices)
        for (key, vertex) in storage {
            var entry = vertexList.nestedContainer(keyedBy: VertexKeys.self)
            try entry.encode(key, forKey: .key)
            try entry.encode(vertex.value, forKey: .value)
        }
        var edgeList = container.nestedUnkeyedContainer(forKey: .edges)
        for edge in edgeValues.keys.sorted(by: { $0.id < $1.id }) {
            var entry = edgeList.nestedContainer(keyedBy: EdgeKeys.self)
            try entry.encode(edge.source, forKey: .source)
            try entry.encode(edge.destination, forKey: .destination)
            try entry.encode(self[edge], forKey: .value)
        }
    }
}

extension KeyedGraph: Decodable where Key: Decodable, VertexValue: Decodable, EdgeValue: Decodable {
    /// Decodes a graph, rejecting repeated keys and edges whose endpoints are missing.
    public init(from decoder: any Decoder) throws {
        self.init()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        var vertexList = try container.nestedUnkeyedContainer(forKey: .vertices)
        while !vertexList.isAtEnd {
            let entry = try vertexList.nestedContainer(keyedBy: VertexKeys.self)
            let key = try entry.decode(Key.self, forKey: .key)
            guard !contains(vertex: key) else {
                throw DecodingError.dataCorruptedError(forKey: .key, in: entry, debugDescription: "Repeated vertex key \(key)")
            }
            storage[key] = Vertex(value: try entry.decode(VertexValue.self, forKey: .value))
        }
        var edgeList = try container.nestedUnkeyedContainer(forKey: .edges)
        while !edgeList.isAtEnd {
            let entry = try edgeList.nestedContainer(keyedBy: EdgeKeys.self)
            let source = try entry.decode(Key.self, forKey: .source)
            let destination = try entry.decode(Key.self, forKey: .destination)
            let value = try entry.decode(EdgeValue.self, forKey: .value)
            guard addEdge(from: source, to: destination, value: value) != nil else {
                throw DecodingError.dataCorruptedError(
                    forKey: .source,
                    in: entry,
                    debugDescription: "The edge from \(source) to \(destination) references a missing vertex"
                )
            }
        }
    }
}

extension CostDefinition {
    /// Reads a nonnegative cost from a keyed graph's edge value. Pass `\.self` when the value is the cost.
    /// - Precondition: All costs are nonnegative. Only costs read by the algorithm are checked.
    @inlinable
    public static func nonnegativeValue<Key, VertexValue, EdgeValue, Value>(_ extract: @escaping (EdgeValue) -> Value) -> Self
    where Graph == KeyedGraph<Key, VertexValue, EdgeValue>, Cost == Nonnegative<Value> {
        .nonnegative(.value(extract))
    }
}
