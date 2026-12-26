// Match incomplete search configurations so Swift can point to the missing goal or adapter.
// A strategy can already support traversal or all pairs directly. Prefer those operations.
extension IncidenceGraph {
    @available(*, unavailable, message: "Specify a destination or set a goal with '.until { ... }' on the strategy.")
    public func shortestPath<A: ShortestPathUntilAlgorithm>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? where A.Graph == Self {
        fatalError("unavailable")
    }

    @available(*, unavailable, message: "Specify a destination or set a goal with '.until { ... }' on the strategy.")
    public func shortestDistance<A: ShortestDistanceAlgorithm>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Self {
        fatalError("unavailable")
    }

    @available(*, unavailable, message: "Specify a destination or set a goal with '.until { ... }' on the strategy.")
    public func allShortestPaths<A: AllShortestPathsUntilAlgorithm>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] where A.Graph == Self {
        fatalError("unavailable")
    }

    @_disfavoredOverload
    @available(*, unavailable, message: "Append '.traversal()' to collect the vertices and edges examined by this search.")
    public func traverse<A: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        using algorithm: A
    ) -> TraversalResult<VertexDescriptor, EdgeDescriptor>
    where A.Event: VertexExaminedEvent & EdgeExaminedEvent, A.Event.ExaminedVertex == VertexDescriptor, A.Event.ExaminedEdge == EdgeDescriptor {
        fatalError("unavailable")
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    @_disfavoredOverload
    @available(*, unavailable, message: "Append '.allPairs()' to run this strategy from each vertex.")
    public func shortestPathsForAllPairs<W>(
        using algorithm: some SingleSourceShortestPathAlgorithm<Self, W>
    ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, W> {
        fatalError("unavailable")
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    @available(*, unavailable, message: "Append '.recordingAllPredecessors()' to BFS to keep tied paths.")
    public func allShortestPaths(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: BreadthFirstSearch<Self>
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
        fatalError("unavailable")
    }
}

extension ContextualBreadthFirstSearch {
    @available(*, unavailable, message: "To keep tied paths, use an endpoint rule with '.allowingTraversal { from, to in ... }' or filter the graph first.")
    public func recordingAllPredecessors() -> AllPredecessors<Graph, Event> {
        fatalError("unavailable")
    }
}
