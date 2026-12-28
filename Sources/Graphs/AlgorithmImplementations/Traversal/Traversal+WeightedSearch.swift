#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Configures A* before selecting which edges to collect with `traversal(edges:)`.
        @inlinable
        public static func aStar<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>,
            heuristic: Heuristic<G, W.Distance>
        ) -> AStar<G, W, W.Distance, W.Distance>
        where Self == SearchTraversal<AStar<G, W, W.Distance, W.Distance>>, G.VertexDescriptor: Hashable {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<G: IncidenceGraph & EdgeValuedGraph>(
            heuristic: Heuristic<G, G.Payload.Distance>
        ) -> AStar<G, G.Payload, G.Payload.Distance, G.Payload.Distance>
        where
            Self == SearchTraversal<AStar<G, G.Payload, G.Payload.Distance, G.Payload.Distance>>,
            G.VertexDescriptor: Hashable,
            G.Payload: NonnegativeWeight
        {
            .init(weight: .value, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Configures A* with a custom priority before selecting the traversal edges.
        @inlinable
        public static func aStar<G: IncidenceGraph, W: NonnegativeWeight, H: AdditiveArithmetic, F: Comparable>(
            weight: CostDefinition<G, W>,
            heuristic: Heuristic<G, H>,
            calculateTotalCost: @escaping (W.Distance, H) -> F
        ) -> AStar<G, W, H, F>
        where Self == SearchTraversal<AStar<G, W, H, F>>, G.VertexDescriptor: Hashable {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<G: IncidenceGraph & EdgeValuedGraph, H: AdditiveArithmetic, F: Comparable>(
            heuristic: Heuristic<G, H>,
            calculateTotalCost: @escaping (G.Payload.Distance, H) -> F
        ) -> AStar<G, G.Payload, H, F>
        where Self == SearchTraversal<AStar<G, G.Payload, H, F>>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Append `.traversal()` to collect examined edges. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @inlinable
        public static func dijkstra<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> Dijkstra<G, W>
        where Self == SearchTraversal<Dijkstra<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Append `.traversal()` to collect examined edges. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Dijkstra<G, G.Payload>
        where Self == SearchTraversal<Dijkstra<G, G.Payload>>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value)
        }

        /// Append `.traversal()` to collect examined edges. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> UniformCostSearch<G, W>
        where Self == SearchTraversal<UniformCostSearch<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Append `.traversal()` to collect examined edges. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> UniformCostSearch<G, G.Payload>
        where
            Self == SearchTraversal<UniformCostSearch<G, G.Payload>>,
            G.VertexDescriptor: Hashable,
            G.Payload: NonnegativeWeight
        {
            .init(weight: .value)
        }
    }
#endif
