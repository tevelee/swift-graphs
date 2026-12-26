extension InlineGraph: ExpressibleByDictionaryLiteral where Edge == SimpleEdge<Vertex> {
    /// Creates a directed graph that lists the successors of each vertex.
    ///
    /// ```swift
    /// let modules: InlineGraph = ["App": ["UI", "Core"], "UI": ["Core"], "Mock": []]
    /// ```
    ///
    /// The keys come first in vertex order, followed by the vertices that appear only as successors.
    /// A repeated successor adds a parallel edge, and a repeated key adds to the edges it already has.
    @inlinable
    public init(dictionaryLiteral rows: (Vertex, [Vertex])...) {
        self.init()
        registerVertices(rows.lazy.map(\.0))
        for (source, destinations) in rows {
            for destination in destinations { addEdge(from: source, to: destination) }
        }
    }
}

extension KeyedGraph: ExpressibleByDictionaryLiteral where VertexValue == NoValue {
    /// Creates a directed graph that lists the weight of the edge to each successor.
    ///
    /// ```swift
    /// let roads: WeightedGraph = ["SF": ["LA": 380, "Vegas": 570], "LA": ["Vegas": 270], "Island": [:]]
    /// ```
    ///
    /// The keys come first in vertex order, followed by the vertices that appear only as successors.
    /// A repeated successor adds a parallel edge, and a repeated key adds to the edges it already has.
    @inlinable
    public init(dictionaryLiteral rows: (Key, KeyValuePairs<Key, EdgeValue>)...) {
        self.init()
        for (source, _) in rows { self.addVertex(source) }
        for (source, destinations) in rows {
            for (destination, value) in destinations { addEdge(from: source, to: destination, value: value) }
        }
    }
}
