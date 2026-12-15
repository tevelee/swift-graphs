extension BFSSearch {
    /// Visits every permitted edge between consecutive levels, stopping before
    /// expanding the first matching layer. An interrupted layer cannot certify ties.
    func closestGoals(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        matching condition: ((Graph.VertexDescriptor) -> Bool)?,
        observation: AlgorithmObservation<Event>?,
        onVisit: (BreadthFirstSearch<Graph>.Result) -> Void = { _ in },
        onNextLevelEdge: (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.EdgeDescriptor) -> Void
    ) -> [Graph.VertexDescriptor]? {
        guard discoveryLimit != 0, expansions.remaining != 0 else { return nil }
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        return iterator.closestGoals(matching: condition, onVisit: onVisit, onNextLevelEdge: onNextLevelEdge)
    }

    /// Retains every allowed predecessor from the preceding BFS level.
    /// Endpoint rules and hop limits support ties. An interrupted search yields no paths and an incomplete saved result.
    public func recordingAllPredecessors() -> AllPredecessors<Graph, Event> {
        AllPredecessors { graph, source, condition, observation in
            var labels = OptimalPredecessors<Graph, Int>(source: source)
            let goals = closestGoals(
                from: source,
                in: graph,
                matching: condition,
                observation: observation,
                onVisit: { visit in
                    if condition == nil { labels.costs[visit.currentVertex] = visit.settledDistance }
                },
                onNextLevelEdge: { _, to, edge in labels.predecessors[to, default: []].append(edge) }
            )
            guard let goals else { return nil }
            labels.goals = goals
            return labels
        }
    }
}

extension BFSSearch: ShortestPathCountAlgorithm {
    /// Accumulates counts from the previous level, including parallel edges.
    public func shortestPathCount<Count: Numeric>(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        as type: Count.Type,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Count? {
        var counts: [Graph.VertexDescriptor: Count] = [source: 1]
        let goals = closestGoals(
            from: source,
            in: graph,
            matching: { $0 == destination },
            observation: observation,
            onNextLevelEdge: { from, to, _ in
                counts[to, default: 0] += counts[from, default: 0]
            }
        )
        return goals == nil ? nil : counts[destination, default: 0]
    }
}

extension ShortestPathCountAlgorithm {
    /// Counts routes with the fewest permitted steps.
    @_disfavoredOverload
    public static func bfs<G: IncidenceGraph>() -> Self
    where Self == BFSSearch<G>, G.VertexDescriptor: Hashable { .init() }
}

extension AllShortestPathsAlgorithm {
    /// Configures BFS before selecting `recordingAllPredecessors()`.
    public static func bfs<G: IncidenceGraph>() -> BFSSearch<G>
    where Self == AllPredecessors<G, BFSSearch<G>.Event>, G.VertexDescriptor: Hashable { .init() }
}

extension AllShortestPathsUntilAlgorithm {
    /// Configures BFS before selecting `recordingAllPredecessors()`.
    public static func bfs<G: IncidenceGraph>() -> BFSSearch<G>
    where Self == AllPredecessors<G, BFSSearch<G>.Event>, G.VertexDescriptor: Hashable { .init() }
}
