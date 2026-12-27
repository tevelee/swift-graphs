/// Marks a keyed vertex or edge that carries no stored value.
public struct NoValue: Hashable, Codable, Sendable {
    /// Creates the unique empty value.
    public init() {}

    // A cast alone would also match Optional<NoValue>, which has a real stored value.
    @inlinable
    static func instance<Value>(for type: Value.Type) -> Value? {
        type == NoValue.self ? NoValue() as? Value : nil
    }
}

/// A keyed graph with values only on its edges.
public typealias WeightedGraph<Key: Hashable, Weight> = KeyedGraph<Key, NoValue, Weight>

extension KeyedGraph where VertexValue == NoValue {
    /// Inserts a key if it is missing, preserving any incident edges.
    @inlinable
    public mutating func addVertex(_ key: Key) {
        _ = index(of: key, addingWith: NoValue())
    }

    /// Builds a graph from an edge builder, adding endpoints in encounter order.
    @inlinable
    public init(@ArrayBuilder<(Key, Key, EdgeValue)> edges: () -> [(Key, Key, EdgeValue)]) {
        self.init(edges: edges())
    }

    /// Lists vertices first, then creates missing endpoints in encounter order.
    /// Each tuple adds a distinct directed edge, including repeated endpoint pairs.
    ///
    /// ```swift
    /// let roads = WeightedGraph<String, UInt>(vertices: ["Island"]) {
    ///     ("SF", "LA", 380)
    ///     ("SF", "Vegas", 570)
    /// }
    /// ```
    @inlinable
    public init(vertices: some Sequence<Key>, @ArrayBuilder<(Key, Key, EdgeValue)> edges: () -> [(Key, Key, EdgeValue)]) {
        self.init(vertices: vertices, edges: edges())
    }

    /// Builds a graph from an array of source, destination and value triples.
    /// The graph supplies the types of all three elements in each literal.
    ///
    /// ```swift
    /// let line = WeightedGraph<Int?, UInt?>(edges: [(nil, 1, 4), (1, 2, nil)])
    /// ```
    @_disfavoredOverload  // Preserve the inferred type of a saved builder such as Line.init(edges:).
    @inlinable
    public init(edges: [(Key, Key, EdgeValue)]) {
        self.init(edges: edges.lazy)
    }

    /// Lists vertices first, then adds each triple in array order.
    /// The key type applies to both endpoints, even when only one is nil.
    @_disfavoredOverload
    @inlinable
    public init(vertices: some Sequence<Key>, edges: [(Key, Key, EdgeValue)]) {
        self.init(vertices: vertices, edges: edges.lazy)
    }

    /// Builds the graph from edges that are only known at run time, such as rows of a file.
    ///
    /// ```swift
    /// let trains = WeightedGraph(edges: timetable.map { ($0.from, $0.to, $0.minutes) })
    /// ```
    ///
    /// Each element adds a distinct directed edge, including repeated endpoint pairs.
    @inlinable
    public init(edges: some Sequence<(Key, Key, EdgeValue)>) {
        self.init(vertices: EmptyCollection<Key>(), edges: edges)
    }

    /// Reads the vertex sequence once before consuming the edges.
    /// A repeated vertex keeps its first position. Missing endpoints follow in encounter order.
    ///
    /// ```swift
    /// let roads = WeightedGraph(vertices: 0 ..< 4, edges: [(0, 1, 5), (1, 2, 8)])
    /// ```
    @inlinable
    public init(vertices: some Sequence<Key>, edges: some Sequence<(Key, Key, EdgeValue)>) {
        self.init()
        for vertex in vertices { self.addVertex(vertex) }
        for (source, destination, value) in edges { addEdge(from: source, to: destination, value: value) }
    }
}

extension KeyedGraph where VertexValue == NoValue {
    /// Adds an edge, together with any endpoint the graph does not have yet.
    ///
    /// ```swift
    /// var roads = WeightedGraph<String, UInt>()
    /// roads.addEdge(from: "SF", to: "LA", value: 380)
    /// ```
    ///
    /// The edge joins any other edge between the same endpoints. A new source comes before a new destination in vertex order.
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Key, to destination: Key, value: EdgeValue) -> KeyedEdge<Key> {
        let sourceIndex = index(of: source, addingWith: NoValue())
        let destinationIndex = index(of: destination, addingWith: NoValue())
        return appendEdge(from: source, at: sourceIndex, to: destination, at: destinationIndex, value: value)
    }
}
