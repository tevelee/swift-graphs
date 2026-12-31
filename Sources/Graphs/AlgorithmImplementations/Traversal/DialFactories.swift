#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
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
    }

    extension SearchAlgorithm where Self: ShortestDistancesAlgorithm {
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

    extension ShortestDistanceAlgorithm where Self: SearchAlgorithm {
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
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm {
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

    extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm & SearchAlgorithm {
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
    }

    extension ShortestPathAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm & ShortestDistanceAlgorithm {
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

    extension SingleSourceShortestPathAlgorithm {
        /// Assign each edge an `Int` cost in `0...maximumEdgeWeight`, for example `.value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Reads stored integers in `0...maximumEdgeWeight`. For labels or records, use `.dial(maximumEdgeWeight:weight:)`. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .integerValue)
        }

        /// Assign each edge an `Int` cost of zero or one, for example `.value { $0 == "toll" ? 1 : 0 }`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Reads stored integer zeros and ones. For labels or records, use `.zeroOneBFS(weight:)`. Distances are `Int`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Dial<G>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(binaryWeight: .integerValue)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Use `shortestPathsForAllPairs(repeating: .dial(maximumEdgeWeight: 3, weight: .uniform(1)))`. With `using:`, append `.allPairs()`.
        /// Assign each edge an `Int` cost in `0...maximumEdgeWeight`, for example `.value(\.minutes)`.
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: weight)
        }

        /// Use `shortestPathsForAllPairs(repeating: .dial(maximumEdgeWeight: 3))`. With `using:`, append `.allPairs()`.
        /// Reads stored integers in `0...maximumEdgeWeight`. For labels or records, use `.dial(maximumEdgeWeight:weight:)`.
        @_disfavoredOverload
        @inlinable
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(maximumEdgeWeight: maximumEdgeWeight, weight: .integerValue)
        }

        /// Use `shortestPathsForAllPairs(repeating: .zeroOneBFS(weight: .uniform(1)))`. With `using:`, append `.allPairs()`.
        /// Assign each edge an `Int` cost of zero or one, for example `.value { $0 == "toll" ? 1 : 0 }`.
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(weight: CostDefinition<G, Int>) -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable {
            .init(binaryWeight: weight)
        }

        /// Use `shortestPathsForAllPairs(repeating: .zeroOneBFS())`. With `using:`, append `.allPairs()`.
        /// Reads stored integer zeros and ones. For labels or records, use `.zeroOneBFS(weight:)`.
        @_disfavoredOverload
        @inlinable
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Dial<G>
        where Self == RepeatedSingleSource<Dial<G>>, G.VertexDescriptor: Hashable, G.Payload: BinaryInteger {
            .init(binaryWeight: .integerValue)
        }
    }
#endif
