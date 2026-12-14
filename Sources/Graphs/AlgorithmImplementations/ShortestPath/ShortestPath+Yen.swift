#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Creates a Yen shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Yen shortest path algorithm instance.
        @_disfavoredOverload
        @inlinable
        public static func yen<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == Yen<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    /// Compatibility name for the shared Yen strategy.
    public typealias YenShortestPath<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> =
        Yen<Graph, EdgeWeight> where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable

    extension Yen: ShortestPathAlgorithm {
        /// Edge costs used for every query.
        public var weight: CostDefinition<Graph, EdgeWeight> { edgeWeight }

        /// Creates a reusable strategy with the supplied edge costs.
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.init(edgeWeight: weight)
        }
    }
#endif
