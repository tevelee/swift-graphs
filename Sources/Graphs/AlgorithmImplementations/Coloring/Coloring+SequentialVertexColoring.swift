#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension GreedyColoringAlgorithm where Graph: BidirectionalGraph {
        /// Colors vertices in the supplied strict weak order, preserving vertex-list order for ties.
        public func ordered(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> SequentialVertexColoringAlgorithm<Graph, Color>
        {
            ordered(using: SortedVertexOrdering<Graph> { $0.vertices().sorted(by: precedes) })
        }

        /// Applies the greedy rule in the supplied vertex order. Attach observers after choosing the order.
        public func ordered(using order: some VertexOrderingAlgorithm<Graph>) -> SequentialVertexColoringAlgorithm<Graph, Color> {
            .init(using: order)
        }
    }

    extension ColoringAlgorithm where Color == Int {
        /// Creates a Sequential Vertex Coloring algorithm.
        ///
        /// - Parameter orderingAlgorithm: The vertex ordering algorithm to use
        /// - Returns: A new Sequential Vertex Coloring algorithm
        @inlinable
        public static func sequential<Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph>(
            orderUsing orderingAlgorithm: some VertexOrderingAlgorithm<Graph>
        ) -> Self where Self == SequentialVertexColoringAlgorithm<Graph, Int>, Graph.VertexDescriptor: Hashable {
            .init(using: orderingAlgorithm)
        }
    }

    extension SequentialVertexColoringAlgorithm: ColoringAlgorithm {}
#endif
