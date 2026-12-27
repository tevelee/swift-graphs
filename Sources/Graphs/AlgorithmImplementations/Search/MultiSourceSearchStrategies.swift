extension MultiSourceSearchAlgorithm where SearchSequence.Element.SettledDistance == Distance {
    // Defer both observation and seeding until iteration. Every pass owns a fresh frontier.
    @inlinable
    func seededVisits(
        from sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?,
        canStart: Bool = true,
        exhausted: @escaping (SearchSequence.Iterator) -> Bool = { _ in true },
        seed: @escaping (inout SearchSequence.Iterator, ArraySlice<Graph.VertexDescriptor>) -> Void
    ) -> MultiSourceVisits<SearchSequence, Distance> {
        MultiSourceVisits(
            searchedGraph: graph,
            start: { later in
                guard canStart, let first = sources.first else { return nil }
                var iterator = search(from: first, in: graph, observation: observation).makeIterator(observation: later)
                guard !graph.hasRunOut else { return nil }
                seed(&iterator, sources.dropFirst())
                return iterator
            },
            distance: { $0.settledDistance },
            isComplete: { iterator in iterator.map(exhausted) ?? sources.isEmpty }
        )
    }
}

extension BreadthFirstSearch: MultiSourceSearchAlgorithm {
    /// Enqueues distinct roots in input order. Each root consumes one discovery.
    /// Endpoint rules and hop limits share one discovery table across all roots.
    @inlinable
    public func search(
        fromAnyOf sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MultiSourceVisits<BreadthFirstSearchVisits<Graph>, Int> {
        search(fromAnyOf: sources, in: graph, observation: observation, separatingOrigins: false)
    }

    @inlinable
    func search(
        fromAnyOf sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?,
        separatingOrigins: Bool
    ) -> MultiSourceVisits<SearchSequence, Int> {
        seededVisits(
            from: sources,
            in: graph,
            observation: observation,
            canStart: discoveryLimit != 0 && expansions.remaining != 0,
            exhausted: \.exhausted
        ) {
            $0.seedAdditionalRoots($1, separatingOrigins: separatingOrigins)
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension Dijkstra: MultiSourceSearchAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Seeds one priority queue with each distinct starting vertex at zero cost.
        @inlinable
        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<ObservedAlgorithm<DijkstraVisits<Graph, EdgeWeight>>, Weight> {
            seededVisits(
                from: sources,
                in: graph,
                observation: observation,
                canStart: configuration.expansions.remaining != 0,
                exhausted: \.state.exhausted
            ) {
                $0.state.seedAdditionalRoots($1)
            }
        }
    }

    extension UniformCostSearch: MultiSourceSearchAlgorithm {
        /// Seeds distinct roots at zero cost and skips weight reads into settled vertices.
        @inlinable
        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<SearchSequence, Weight> {
            seededVisits(
                from: sources,
                in: graph,
                observation: observation,
                canStart: configuration.expansions.remaining != 0,
                exhausted: \.exhausted
            ) {
                $0.base.state.seedAdditionalRoots($1)
            }
        }
    }
#endif
