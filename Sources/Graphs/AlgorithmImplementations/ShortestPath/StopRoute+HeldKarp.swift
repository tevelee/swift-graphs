#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension StopRouteAlgorithm {
        /// Finds the best order of up to 16 stops with the Held–Karp algorithm. The given search measures the legs.
        ///
        /// ```swift
        /// let hike = maze.shortestRoute(from: start, visiting: keys, using: .heldKarp(using: .bfs()))
        /// ```
        ///
        /// - Parameter search: A search that settles vertices in order of distance, such as `.bfs()` or `.dijkstra(weight:)`.
        /// - Returns: A configured ``HeldKarp`` strategy.
        @inlinable
        public static func heldKarp<Search: SearchAlgorithm>(using search: Search) -> Self
        where
            Self == HeldKarp<Search>,
            Search.Graph.VertexDescriptor: Hashable,
            Search.SearchSequence: SettledSearch,
            Search.SearchSequence.Element.Vertex == Search.Graph.VertexDescriptor,
            Search.SearchSequence.Element.Edge == Search.Graph.EdgeDescriptor,
            Search.SearchSequence.Element.SettledDistance: AdditiveArithmetic & Comparable
        {
            .init(using: search)
        }
    }

    extension StopRouteAlgorithm {
        /// Finds the best order of up to 16 stops with the Held–Karp algorithm, over legs measured with Dijkstra's algorithm.
        ///
        /// - Parameter weight: The cost of each edge.
        /// - Returns: A configured ``HeldKarp`` strategy.
        @inlinable
        public static func heldKarp<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == HeldKarp<DijkstraSearch<Graph, EdgeWeight>>, Graph.VertexDescriptor: Hashable {
            .init(using: DijkstraSearch(weight: weight))
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func heldKarp<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == HeldKarp<DijkstraSearch<Graph, Nonnegative<Graph.Payload>>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        {
            .init(using: DijkstraSearch(weight: .nonnegative(.value)))
        }
    }
#endif
