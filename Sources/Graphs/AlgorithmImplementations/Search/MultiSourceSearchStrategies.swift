import HashTreeCollections

extension MultiSourceSearchAlgorithm where Self: SearchAlgorithm, SearchSequence.Element.SettledDistance == Distance {
    // Defer both observation and seeding until iteration. Every pass owns a fresh frontier.
    @inlinable
    func seededVisits(
        from sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?,
        canStart: Bool = true,
        exhausted: @escaping (SearchSequence.Iterator) -> Bool = { _ in true },
        finish: @escaping MultiSourceVisits<SearchSequence, Distance>.Finish,
        seed: @escaping (inout SearchSequence.Iterator, ArraySlice<Graph.VertexDescriptor>) -> Void
    ) -> MultiSourceVisits<SearchSequence, Distance> {
        var visits = MultiSourceVisits<SearchSequence, Distance>(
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
        // Observed queries must still publish the goal's complete event stream.
        if observation == nil { visits.finish = finish }
        return visits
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
            exhausted: \.exhausted,
            finish: { iterator, isGoal, includingPath in
                guard let visit = iterator.firstGoal(until: isGoal) else { return nil }
                let depth = visit.depth()
                guard includingPath, !iterator.graph.hasRunOut else { return (depth, nil) }
                let path = GraphPath(from: visit.source, to: visit.currentVertex, in: iterator.graph, limit: depth) {
                    iterator.discoveries.vertices[$0]?.predecessor
                }
                return (depth, path)
            },
            seed: { $0.seedAdditionalRoots($1, separatingOrigins: separatingOrigins) }
        )
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension WeightedSearchState {
        @inlinable
        mutating func goal(
            until isGoal: (G.VertexDescriptor) -> Bool,
            includingPath: Bool,
            skippingSettledDestinations: Bool
        )
            -> (Weight, GraphPath<G.VertexDescriptor, G.EdgeDescriptor>?)?
        {
            guard
                let vertex = next(
                    skippingSettledDestinations: skippingSettledDestinations,
                    observation: nil,
                    expandingGoal: false,
                    until: isGoal
                ), let label = labels.byVertex[vertex], !graph.hasRunOut
            else { return nil }
            guard includingPath else { return (label.distance, nil) }
            let root = origins?[vertex] ?? source
            let path = GraphPath(from: root, to: vertex, in: graph, limit: labels.byVertex.count) { labels.byVertex[$0]?.predecessor }
            return (label.distance, path)
        }
    }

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
                exhausted: \.state.exhausted,
                finish: { $0.state.goal(until: $1, includingPath: $2, skippingSettledDestinations: false) },
                seed: { $0.state.seedAdditionalRoots($1) }
            )
        }
    }

    extension UniformCostSearch: MultiSourceSearchAlgorithm {
        /// Seeds distinct roots at zero cost and skips weight reads into settled vertices.
        @inlinable
        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<ObservedAlgorithm<UniformCostSearchVisits<Graph, EdgeWeight>>, Weight> {
            seededVisits(
                from: sources,
                in: graph,
                observation: observation,
                canStart: configuration.expansions.remaining != 0,
                exhausted: \.exhausted,
                finish: { $0.base.state.goal(until: $1, includingPath: $2, skippingSettledDestinations: true) },
                seed: { $0.base.state.seedAdditionalRoots($1) }
            )
        }
    }
#endif
