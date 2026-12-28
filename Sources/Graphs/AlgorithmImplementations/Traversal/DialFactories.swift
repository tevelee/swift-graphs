#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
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
    }

    extension SearchAlgorithm where Self: ShortestDistancesAlgorithm {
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

    extension ShortestDistanceAlgorithm where Self: SearchAlgorithm {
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
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm {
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

    extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm & SearchAlgorithm {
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
    }

    extension ShortestPathAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm & ShortestDistanceAlgorithm {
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

    extension SingleSourceShortestPathAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses stored integers in `0...maximumEdgeWeight` as costs. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .integerValue)
        }

        /// Uses a deque when every edge costs zero or one.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses stored zeros and ones as costs. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(binaryWeight: .integerValue)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Uses distance buckets for integer edge costs in the specified range.
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Uses stored integers in `0...maximumEdgeWeight` as costs. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .integerValue)
        }

        /// Uses a deque when every edge costs zero or one.
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(weight: CostDefinition<G, Int>) -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Uses stored zeros and ones as costs. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(binaryWeight: .integerValue)
        }
    }
#endif
