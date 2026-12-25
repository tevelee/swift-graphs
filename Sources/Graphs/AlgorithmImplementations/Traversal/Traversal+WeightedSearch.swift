#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Configures A* before selecting which edges to collect with `traversal(edges:)`.
        @inlinable
        public static func aStar<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>,
            heuristic: Heuristic<G, W.Distance>
        ) -> AStarSearch<G, W, W.Distance, W.Distance>
        where Self == SearchTraversal<AStarSearch<G, W, W.Distance, W.Distance>>, G.VertexDescriptor: Hashable {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<G: IncidenceGraph & EdgeValuedGraph>(
            heuristic: Heuristic<G, G.Payload>
        ) -> AStarSearch<G, Nonnegative<G.Payload>, G.Payload, G.Payload>
        where
            Self == SearchTraversal<AStarSearch<G, Nonnegative<G.Payload>, G.Payload, G.Payload>>,
            G.VertexDescriptor: Hashable,
            G.Payload: AdditiveArithmetic & Comparable
        {
            .init(weight: .nonnegative(.value), heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Configures A* with a custom priority before selecting the traversal edges.
        @inlinable
        public static func aStar<G: IncidenceGraph, W: NonnegativeWeight, H: AdditiveArithmetic, F: Comparable>(
            weight: CostDefinition<G, W>,
            heuristic: Heuristic<G, H>,
            calculateTotalCost: @escaping (W.Distance, H) -> F
        ) -> AStarSearch<G, W, H, F>
        where Self == SearchTraversal<AStarSearch<G, W, H, F>>, G.VertexDescriptor: Hashable {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<G: IncidenceGraph & EdgeValuedGraph, H: AdditiveArithmetic, F: Comparable>(
            heuristic: Heuristic<G, H>,
            calculateTotalCost: @escaping (G.Payload, H) -> F
        ) -> AStarSearch<G, Nonnegative<G.Payload>, H, F>
        where Self == SearchTraversal<AStarSearch<G, Nonnegative<G.Payload>, H, F>>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Configures Dijkstra before selecting the traversal edges.
        @inlinable
        public static func dijkstra<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> DijkstraSearch<G, W>
        where Self == SearchTraversal<DijkstraSearch<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> DijkstraSearch<G, Nonnegative<G.Payload>>
        where Self == SearchTraversal<DijkstraSearch<G, Nonnegative<G.Payload>>>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value))
        }

        /// Configures uniform-cost search before selecting the traversal edges.
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> UniformCostSearchAlgorithm<G, W>
        where Self == SearchTraversal<UniformCostSearchAlgorithm<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> UniformCostSearchAlgorithm<G, Nonnegative<G.Payload>>
        where
            Self == SearchTraversal<UniformCostSearchAlgorithm<G, Nonnegative<G.Payload>>>,
            G.VertexDescriptor: Hashable,
            G.Payload: AdditiveArithmetic & Comparable
        {
            .init(weight: .nonnegative(.value))
        }
    }
#endif
