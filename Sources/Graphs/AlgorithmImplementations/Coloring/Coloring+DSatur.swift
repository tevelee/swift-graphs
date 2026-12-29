#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ColoringAlgorithm where Color == Int {
        /// Assigns `Int` colors by saturation degree. Use `DSatur()` to infer a different palette.
        ///
        /// - Returns: A DSatur coloring algorithm instance.
        @inlinable
        public static func dsatur<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == DSatur<Graph, Int>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }

    extension DSatur: ColoringAlgorithm {}
#endif
