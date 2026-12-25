#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ColoringAlgorithm where Color == Int {
        /// Creates a Welsh-Powell coloring algorithm.
        ///
        /// - Returns: A Welsh-Powell coloring algorithm instance.
        @inlinable
        public static func welshPowell<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == WelshPowellColoring<Graph, Int>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }

    extension WelshPowellColoring: ColoringAlgorithm {}
#endif
