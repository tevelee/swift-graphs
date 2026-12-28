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
        /// Starts every source at zero cost. Read an unsigned field with `.value(\.minutes)`.
        ///
        /// For an edge label, map it to a cost with `.value { $0 == "express" ? UInt(3) : 7 }`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == Dijkstra<Graph, EdgeWeight> {
            .init(weight: weight)
        }

        /// Reads stored nonnegative weights. To choose the cost of each edge, use `.dijkstra(weight:)`.
        ///
        /// For signed weights known to be nonnegative, pass `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == Dijkstra<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight {
            .init(weight: .value)
        }

        /// Skips weight reads for edges into vertices already settled from any source.
        ///
        /// Use `.value(\.fare)` for an unsigned fare or `.nonnegative(.value(\.fare))` for a signed fare known to be nonnegative.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == UniformCostSearch<Graph, EdgeWeight> {
            Dijkstra(weight: weight).skippingSettledDestinations()
        }

        /// Reads stored nonnegative weights. To choose the cost of each edge, use `.uniformCostSearch(weight:)`.
        ///
        /// For signed weights known to be nonnegative, pass `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == UniformCostSearch<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight {
            Dijkstra(weight: .value).skippingSettledDestinations()
        }

        /// Assign each edge an `Int` cost in `0...maximumEdgeWeight`, for example `.value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Assign each edge an `Int` cost of zero or one, for example `.value { $0 == "toll" ? 1 : 0 }`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Reads stored integers in `0...maximumEdgeWeight`. For labels or records, use `.dial(maximumEdgeWeight:weight:)`. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .integerValue)
        }

        /// Reads stored integer zeros and ones. For labels or records, use `.zeroOneBFS(weight:)`. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(binaryWeight: .integerValue)
        }
    }
#endif
