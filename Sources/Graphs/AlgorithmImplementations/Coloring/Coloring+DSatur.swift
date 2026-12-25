#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ColoringAlgorithm where Color == Int {
        /// Creates a DSatur coloring algorithm.
        ///
        /// - Returns: A DSatur coloring algorithm instance.
        @inlinable
        public static func dsatur<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == DSaturColoring<Graph, Int>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }

    extension DSaturColoring: ColoringAlgorithm {}
#endif
