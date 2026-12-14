extension BFSSearch {
    /// Visits every permitted edge between consecutive levels, stopping before
    /// expanding the first matching layer. An interrupted layer cannot certify ties.
    func closestGoals(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        matching condition: (Graph.VertexDescriptor) -> Bool,
        observation: AlgorithmObservation<Event>?,
        onNextLevelEdge: (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.EdgeDescriptor) -> Void
    ) -> [Graph.VertexDescriptor]? {
        guard discoveryLimit != 0, expansions.remaining != 0 else { return nil }
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        while !iterator.queue.isEmpty {
            guard !graph.hasRunOut else { return nil }
            let goals = iterator.queue.filter(condition)
            if !goals.isEmpty { return Array(goals) }
            for _ in 0 ..< iterator.queue.count {
                guard !graph.hasRunOut, iterator.discoveries.vertices.count != discoveryLimit,
                    iterator.advance(recordingTies: true, onNextLevelEdge: onNextLevelEdge) != nil,
                    iterator.discoveries.vertices.count != discoveryLimit
                else { return nil }
            }
        }
        return []
    }

    /// Retains every allowed predecessor from the preceding BFS level.
    /// Returns no paths when a budget interrupts that level.
    public func recordingAllPredecessors() -> AllPredecessors<Graph, Event> {
        AllPredecessors { graph, source, condition, observation, predecessors in
            closestGoals(from: source, in: graph, matching: condition, observation: observation) { from, to, edge in
                predecessors.record(from: from, to: to, via: edge)
            } ?? []
        }
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Counts minimum-hop routes without materializing paths. Parallel edges count separately.
    /// Returns zero if unreachable and nil if a budget or cancellation interrupted a level.
    public func shortestPathCount<Count: Numeric>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        as type: Count.Type = Int.self,
        using strategy: BFSSearch<Self> = .init()
    ) -> Count? {
        var counts: [VertexDescriptor: Count] = [source: 1]
        let goals = strategy.closestGoals(
            from: source,
            in: self,
            matching: { $0 == destination },
            observation: nil,
            onNextLevelEdge: { from, to, _ in
                counts[to, default: 0] += counts[from, default: 0]
            }
        )
        return goals == nil ? nil : counts[destination, default: 0]
    }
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
