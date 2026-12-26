extension InlineGraph where Edge == SimpleEdge<Vertex> {
    /// Copies the vertices and edges of another graph, such as a filtered view, into a graph you can edit.
    ///
    /// ```swift
    /// var open = InlineGraph(trains.filterVertices { $0 != "Paris" })
    /// open.addEdge(from: "London", to: "Brussels")
    /// ```
    ///
    /// The copy requests the vertex listing once. Vertices, parallel edges and the edges of each vertex keep their order. An undirected edge becomes two directed ones.
    /// Edges without a destination are skipped.
    /// - Complexity: Expected O(V + E).
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph>(_ graph: Original) where Original.VertexDescriptor == Vertex {
        self.init()
        let cancellation = GraphCancellation(Original.self)
        let vertices = cancellation.collected(graph.vertices())
        cancellation.forEach(vertices) { addVertex($0) }
        cancellation.forEach(vertices) { source in
            graph.forEachDestination(from: source, cancellation: cancellation) { _, destination in
                addEdge(from: source, to: destination)
            }
        }
    }
}

extension KeyedGraph where VertexValue == NoValue {
    /// Copies the vertices, edges and edge values of another graph, such as a filtered view, into a graph you can edit.
    ///
    /// ```swift
    /// var open = WeightedGraph(roads.filterVertices { $0 != "LA" })
    /// open.addEdge(from: "SF", to: "Vegas", value: 570)
    /// ```
    ///
    /// The copy requests the vertex listing once. Vertices, parallel edges and the edges of each vertex keep their order. An undirected edge becomes two directed ones.
    /// Edges without a destination are skipped. The copied edges have new descriptors.
    /// - Complexity: Expected O(V + E).
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: Original)
    where Original.VertexDescriptor == Key, Original.Payload == EdgeValue {
        self.init(graph, weight: .value)
    }

    /// Copies the vertices and edges of another graph and computes the value of each edge.
    ///
    /// ```swift
    /// let hops = WeightedGraph(trains, weight: .unit)
    /// let hours = WeightedGraph(roads, weight: .value { Double($0) / 100 })
    /// ```
    ///
    /// The copy requests the vertex listing once. Vertices, parallel edges and the edges of each vertex keep their order. An undirected edge becomes two directed ones.
    /// Edges without a destination are skipped. The copied edges have new descriptors.
    /// - Complexity: Expected O(V + E).
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph>(_ graph: Original, weight: CostDefinition<Original, EdgeValue>)
    where Original.VertexDescriptor == Key {
        self.init()
        let cancellation = GraphCancellation(Original.self)
        let vertices = cancellation.collected(graph.vertices())
        cancellation.forEach(vertices) { self.addVertex($0) }
        cancellation.forEach(vertices) { source in
            graph.forEachDestination(from: source, cancellation: cancellation) { edge, destination in
                addEdge(from: source, to: destination, value: weight.costToExplore(edge, graph))
            }
        }
    }
}
