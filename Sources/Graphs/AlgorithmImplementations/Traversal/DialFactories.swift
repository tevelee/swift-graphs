#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .value)
        }

        /// Uses a deque when every edge costs zero or one.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(binaryWeight: .value)
        }
    }

    extension ShortestDistanceAlgorithm where Self: SearchAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .value)
        }

        /// Uses a deque when every edge costs zero or one.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(binaryWeight: .value)
        }
    }

    extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm & SearchAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .value)
        }

        /// Uses a deque when every edge costs zero or one.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(binaryWeight: .value)
        }
    }

    extension SingleSourceShortestPathAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .value)
        }

        /// Uses a deque when every edge costs zero or one.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == DialShortestDistances<G>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(binaryWeight: .value)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == RepeatedSingleSource<DialShortestDistances<G>>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> DialShortestDistances<G>
        where Self == RepeatedSingleSource<DialShortestDistances<G>>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .value)
        }

        /// Uses a deque when every edge costs zero or one.
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(weight: CostDefinition<G, Int>) -> DialShortestDistances<G>
        where Self == RepeatedSingleSource<DialShortestDistances<G>>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DialShortestDistances<G>
        where Self == RepeatedSingleSource<DialShortestDistances<G>>, G.VertexDescriptor: Hashable, G.Payload == Int {
            .init(binaryWeight: .value)
        }
    }
#endif
