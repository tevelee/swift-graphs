extension BreadthFirstSearch {
    /// Visits every permitted edge between consecutive levels, stopping before
    /// expanding the first matching layer. An interrupted layer cannot certify ties.
    @inlinable
    func closestGoals(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        matching condition: ((Graph.VertexDescriptor) -> Bool)?,
        observation: AlgorithmObservation<Event>?,
        onVisit: (BreadthFirstSearchVisits<Graph>.Visit) -> Void = { _ in },
        onNextLevelEdge: (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.EdgeDescriptor) -> Void
    ) -> [Graph.VertexDescriptor]? {
        guard discoveryLimit != 0, expansions.remaining != 0 else { return nil }
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        return iterator.closestGoals(matching: condition, onVisit: onVisit, onNextLevelEdge: onNextLevelEdge)
    }

    /// Retains every allowed predecessor from the preceding BFS level.
    /// Endpoint rules and hop limits support ties. An interrupted search yields no paths and an incomplete saved result.
    @inlinable
    public func recordingAllPredecessors() -> AllPredecessors<Graph, Event> {
        AllPredecessors { graph, rows, source, condition, observation in
            var search = self
            search.rows = rows
            var labels = OptimalPredecessors<Graph, Int>(source: source)
            let goals = search.closestGoals(
                from: source,
                in: graph,
                matching: condition,
                observation: observation,
                onVisit: { visit in
                    guard condition == nil else { return }
                    let distance = visit.settledDistance
                    guard !graph.hasRunOut else { return }
                    labels.costs[visit.currentVertex] = distance
                },
                onNextLevelEdge: { _, to, edge in labels.predecessors[to, default: []].append(edge) }
            )
            guard let goals else { return nil }
            labels.goals = goals
            return labels
        }
    }
}

extension BreadthFirstSearch: ShortestPathCountAlgorithm {
    /// Accumulates counts from the previous level, including parallel edges.
    /// Returns nil for an incomplete search or a result outside the requested integer range.
    @inlinable
    public func shortestPathCount<Count: Numeric>(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        as type: Count.Type,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Count? {
        countRoutes(from: source, to: destination, as: type, cancellation: GraphCancellation(Graph.self)) { add in
            closestGoals(
                from: source,
                in: graph,
                matching: { $0 == destination },
                observation: observation,
                onNextLevelEdge: { from, to, _ in add(from, to) }
            ) != nil
        }
    }
}

extension ShortestPathCountAlgorithm where Self: SearchAlgorithm & TraversalAlgorithm {
    /// Counts routes with the fewest permitted steps.
    @inlinable
    public static func bfs<G: IncidenceGraph>() -> Self
    where Self == BreadthFirstSearch<G>, G.VertexDescriptor: Hashable { .init() }

    /// The same strategy as `bfs()`, spelled out.
    @inlinable
    public static func breadthFirst<G: IncidenceGraph>() -> Self
    where Self == BreadthFirstSearch<G>, G.VertexDescriptor: Hashable { .init() }
}

extension AllShortestPathsAlgorithm {
    /// Configures BFS before selecting `recordingAllPredecessors()`.
    @inlinable
    public static func bfs<G: IncidenceGraph>() -> BreadthFirstSearch<G>
    where Self == AllPredecessors<G, BreadthFirstSearch<G>.Event>, G.VertexDescriptor: Hashable { .init() }

    /// The same strategy as `bfs()`, spelled out.
    @inlinable
    public static func breadthFirst<G: IncidenceGraph>() -> BreadthFirstSearch<G>
    where Self == AllPredecessors<G, BreadthFirstSearch<G>.Event>, G.VertexDescriptor: Hashable { .init() }
}
