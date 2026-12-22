/// A keyed graph with values only on its edges.
public typealias WeightedGraph<Key: Hashable, Weight> = KeyedGraph<Key, Void, Weight>

extension KeyedGraph where VertexValue == Void {
    /// Declares optional vertices first, then creates missing endpoints in encounter order.
    /// Each tuple adds a distinct directed edge, including repeated endpoint pairs.
    ///
    /// ```swift
    /// let roads = WeightedGraph<String, UInt>(vertices: ["Island"]) {
    ///     ("SF", "LA", 380)
    ///     ("SF", "Vegas", 570)
    /// }
    /// ```
    public init(vertices: [Key] = [], @ArrayBuilder<(Key, Key, EdgeValue)> edges: () -> [(Key, Key, EdgeValue)]) {
        self.init(vertices: vertices, edges: edges())
    }

    /// Builds the graph from edges that are only known at run time, such as rows of a file.
    ///
    /// ```swift
    /// let trains = WeightedGraph(edges: timetable.map { ($0.from, $0.to, $0.minutes) })
    /// ```
    ///
    /// The optional vertices come first. Missing endpoints follow in encounter order.
    /// Each element adds a distinct directed edge, including repeated endpoint pairs.
    public init(vertices: [Key] = [], edges: some Sequence<(Key, Key, EdgeValue)>) {
        self.init()
        for vertex in vertices { self[vertex] = () }
        for (source, destination, value) in edges {
            if !contains(vertex: source) { self[source] = () }
            if !contains(vertex: destination) { self[destination] = () }
            addEdge(from: source, to: destination, value: value)
        }
    }
}

extension KeyedGraph where VertexValue == Void {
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
        let sourceIndex = index(of: source, addingWith: ())
        let destinationIndex = index(of: destination, addingWith: ())
        return appendEdge(from: source, at: sourceIndex, to: destination, at: destinationIndex, value: value)
    }
}
