// Rank these factories ahead of the single-source versions in generic helpers that accept both.
extension MultiSourceSearchAlgorithm where Self: SearchAlgorithm & ShortestDistancesAlgorithm & ShortestDistanceAlgorithm & ShortestPathAlgorithm {
    /// Explores vertices level by level, nearest first.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }

    /// The same strategy as `bfs()`, spelled out.
    @_disfavoredOverload
    @inlinable
    public static func breadthFirst<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension MultiSourceSearchAlgorithm where Self: SearchAlgorithm & ShortestDistancesAlgorithm & ShortestDistanceAlgorithm & ShortestPathAlgorithm {
        /// Seeds Dijkstra’s priority queue with all sources at zero cost.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == Dijkstra<Graph, EdgeWeight> {
            .init(weight: weight)
        }

        /// Uses each edge’s stored value as the weight.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == Dijkstra<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight {
            .init(weight: .value)
        }

        /// Skips weight reads for edges into vertices already settled from any source.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == UniformCostSearch<Graph, EdgeWeight> {
            Dijkstra(weight: weight).skippingSettledDestinations()
        }

        /// Uses each edge’s stored value as the weight.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == UniformCostSearch<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight {
            Dijkstra(weight: .value).skippingSettledDestinations()
        }

        /// Uses distance buckets for integer edge costs in the specified range.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses a deque when every edge costs zero or one.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses stored integers in `0...maximumEdgeWeight` as costs. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .integerValue)
        }

        /// Uses stored zeros and ones as costs. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(binaryWeight: .integerValue)
        }
    }
#endif
