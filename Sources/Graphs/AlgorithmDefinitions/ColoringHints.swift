// The shorthand factories choose Int. Prefer them when inferring a palette and
// when completing nested arguments such as .sequential(orderUsing: .…).
extension ColoringAlgorithm {
    @_disfavoredOverload
    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @available(*, unavailable, message: "Use GreedyColoring() to infer the palette from the map or result type.")
    #else
        @available(*, unavailable, message: "Enable the \"Analysis\" trait and use GreedyColoring() for this palette.")
    #endif
    @_alwaysEmitIntoClient
    public static func greedy<Graph: IncidenceGraph & VertexListGraph, Palette: IntegerBasedColor>() -> Self
    where Self == GreedyColoring<Graph, Palette>, Graph.VertexDescriptor: Hashable { .init() }

    @_disfavoredOverload
    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @available(*, unavailable, message: "Use DSatur() to infer the palette from the map or result type.")
    #else
        @available(*, unavailable, message: "Enable the \"Analysis\" trait and use DSatur() for this palette.")
    #endif
    @_alwaysEmitIntoClient
    public static func dsatur<Graph: IncidenceGraph & VertexListGraph, Palette: IntegerBasedColor>() -> Self
    where Self == DSatur<Graph, Palette>, Graph.VertexDescriptor: Hashable { .init() }

    @_disfavoredOverload
    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @available(*, unavailable, message: "Use WelshPowell() to infer the palette from the map or result type.")
    #else
        @available(*, unavailable, message: "Enable the \"Analysis\" trait and use WelshPowell() for this palette.")
    #endif
    @_alwaysEmitIntoClient
    public static func welshPowell<Graph: IncidenceGraph & VertexListGraph, Palette: IntegerBasedColor>() -> Self
    where Self == WelshPowell<Graph, Palette>, Graph.VertexDescriptor: Hashable { .init() }

    @_disfavoredOverload
    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @available(*, unavailable, message: "Use SequentialColoring(using:) to infer the palette from the map or result type.")
    #else
        @available(*, unavailable, message: "Enable the \"Analysis\" trait and use SequentialColoring(using:) for this palette.")
    #endif
    @_alwaysEmitIntoClient
    public static func sequential<Graph: IncidenceGraph & VertexListGraph, Palette: IntegerBasedColor>(
        orderUsing orderingAlgorithm: some VertexOrderingAlgorithm<Graph>
    ) -> Self where Self == SequentialColoring<Graph, Palette>, Graph.VertexDescriptor: Hashable { .init(using: orderingAlgorithm) }
}
