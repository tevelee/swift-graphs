#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension GreedyColoring {
    /// Colors vertices in the supplied strict weak order, preserving vertex-list order for ties.
    @inlinable
    public func ordered(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> SequentialColoring<Graph, Color> {
        ordered(using: .sorted(by: precedes))
    }

    /// Applies the greedy rule in the supplied vertex order. Attach observers after choosing the order.
    @inlinable
    public func ordered(using order: some VertexOrderingAlgorithm<Graph>) -> SequentialColoring<Graph, Color> {
        .init(using: order)
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension ColoringAlgorithm where Color == Int {
    /// Assigns `Int` colors in the supplied order. Use `SequentialColoring(using:)` to infer a different palette.
    ///
    /// - Parameter orderingAlgorithm: The vertex ordering algorithm to use
    /// - Returns: A new Sequential Vertex Coloring algorithm
    @inlinable
    public static func sequential<Graph: IncidenceGraph & VertexListGraph>(
        orderUsing orderingAlgorithm: some VertexOrderingAlgorithm<Graph>
    ) -> Self where Self == SequentialColoring<Graph, Int>, Graph.VertexDescriptor: Hashable {
        .init(using: orderingAlgorithm)
    }
}
