#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension ColoringAlgorithm where Color == Int {
    /// Assigns `Int` colors in Welsh-Powell order. Use `WelshPowell()` to infer a different palette.
    ///
    /// - Returns: A Welsh-Powell coloring algorithm instance.
    @inlinable
    public static func welshPowell<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == WelshPowell<Graph, Int>, Graph.VertexDescriptor: Hashable {
        .init()
    }
}
