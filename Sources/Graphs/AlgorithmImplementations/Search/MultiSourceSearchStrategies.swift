extension BFSSearch: MultiSourceSearchAlgorithm {
    /// Enqueues distinct roots in input order. Each root consumes one discovery.
    public func search(
        fromAnyOf sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MultiSourceVisits<SearchSequence, Int> {
        MultiSourceVisits(
            searchedGraph: graph,
            start: { later in
                guard let first = sources.first, discoveryLimit != 0, expansions.remaining != 0 else { return nil }
                var iterator = search(from: first, in: graph, observation: observation).makeIterator(observation: later)
                iterator.seedAdditionalRoots(sources.dropFirst())
                return iterator
            },
            distance: { Int($0.depth()) }
        )
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraSearch: MultiSourceSearchAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Seeds one priority queue with each distinct starting vertex at zero cost.
        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<SearchSequence, Weight> {
            MultiSourceVisits(
                searchedGraph: graph,
                start: { later in
                    guard let first = sources.first, configuration.expansions.remaining != 0 else { return nil }
                    var iterator = search(from: first, in: graph, observation: observation).makeIterator(observation: later)
                    iterator.state.seedAdditionalRoots(sources.dropFirst())
                    return iterator
                },
                distance: { $0.currentDistance() }
            )
        }
    }
#endif
