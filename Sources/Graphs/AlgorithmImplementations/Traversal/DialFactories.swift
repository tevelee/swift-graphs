#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathsForAllPairsAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @_disfavoredOverload
        public static func dial<G: IncidenceGraph & VertexListGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == RepeatedSingleSource<DialShortestDistances<G>>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses a deque when every edge costs zero or one.
        @_disfavoredOverload
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == RepeatedSingleSource<DialShortestDistances<G>>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }
    }
#endif
