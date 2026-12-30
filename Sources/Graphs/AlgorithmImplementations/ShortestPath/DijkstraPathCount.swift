#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension BacktrackingDijkstra: ShortestPathCountAlgorithm {
        /// Counts vertex-simple minimum-cost routes after completing the destination's
        /// distance level, including ties discovered through zero-cost edges.
        /// Parallel edges count separately. Observers see search events and no path-found events.
        /// Returns zero when unreachable and nil on interruption or fixed-width overflow.
        /// - Complexity: The Dijkstra search plus expected linear time over acyclic
        ///   predecessors. Counting through zero-cost cycles can take exponential time.
        @inlinable
        public func shortestPathCount<Count: Numeric>(
            from source: Vertex,
            to destination: Vertex,
            as type: Count.Type,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Count? {
            guard !graph.hasRunOut,
                let labels = algorithm(in: graph).collect(
                    from: source,
                    rows: rows,
                    matching: { $0 == destination },
                    observation: observation
                ),
                !graph.hasRunOut
            else { return nil }
            guard !labels.goals.isEmpty else { return 0 }
            return countPredecessorPaths(from: source, to: destination, in: graph, predecessors: labels.predecessors, as: type)
        }
    }

    // Keep concrete factory references unambiguous alongside AllShortestPathsAlgorithm.
    extension ShortestPathCountAlgorithm where Self: AllShortestPathsAlgorithm {
        /// Counts minimum-cost routes using nonnegative edge costs.
        @inlinable
        public static func backtrackingDijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == BacktrackingDijkstra<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Counts minimum-cost routes using stored nonnegative weights.
        @_disfavoredOverload
        @inlinable
        public static func backtrackingDijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == BacktrackingDijkstra<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }
#else
    extension DisabledAlgorithm: ShortestPathCountAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestPathCount<Count: Numeric>(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            as type: Count.Type,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> Count? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathCountAlgorithm where Self: AllShortestPathsAlgorithm {
        @_alwaysEmitIntoClient
        public static func backtrackingDijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance>, G.VertexDescriptor: Hashable { disabledTrait() }

        @_alwaysEmitIntoClient
        public static func backtrackingDijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight { disabledTrait() }
    }
#endif
