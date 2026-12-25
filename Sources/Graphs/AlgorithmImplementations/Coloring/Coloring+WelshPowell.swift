#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ColoringAlgorithm where Color == Int {
        /// Creates a Welsh-Powell coloring algorithm.
        ///
        /// - Returns: A Welsh-Powell coloring algorithm instance.
        @inlinable
        public static func welshPowell<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == WelshPowell<Graph, Int>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }

    extension WelshPowell: ColoringAlgorithm {}
#endif
