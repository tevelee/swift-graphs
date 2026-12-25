#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension StopRouteAlgorithm {
        /// Finds a good order of many stops with 2-opt and Or-opt moves. The given search measures the legs.
        ///
        /// ```swift
        /// let hike = maze.shortestRoute(from: start, visiting: keys, using: .twoOpt(using: .bfs()))
        /// ```
        ///
        /// - Parameter search: A search that settles vertices in order of distance, such as `.bfs()` or `.dijkstra(weight:)`.
        /// - Returns: A configured ``TwoOpt`` strategy.
        @inlinable
        public static func twoOpt<Search: SearchAlgorithm>(using search: Search) -> Self
        where
            Self == TwoOpt<Search>,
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
        /// Finds a good order of many stops with 2-opt and Or-opt moves, over legs measured with Dijkstra's algorithm.
        ///
        /// - Parameter weight: The cost of each edge.
        /// - Returns: A configured ``TwoOpt`` strategy.
        @inlinable
        public static func twoOpt<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == TwoOpt<DijkstraSearch<Graph, EdgeWeight>>, Graph.VertexDescriptor: Hashable {
            .init(using: DijkstraSearch(weight: weight))
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func twoOpt<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == TwoOpt<DijkstraSearch<Graph, Nonnegative<Graph.Payload>>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        {
            .init(using: DijkstraSearch(weight: .nonnegative(.value)))
        }
    }
#endif
