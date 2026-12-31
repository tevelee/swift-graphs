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
    @available(*, unavailable, message: "Use 'shortestPathsForAllPairs(repeating:)' to run this strategy from each vertex.")
    public func shortestPathsForAllPairs<W>(
        using algorithm: some SingleSourceShortestPathAlgorithm<Self, W>
    ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, W> {
        fatalError("unavailable")
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    // A concrete BreadthFirstSearch<Self> parameter adds a second set of modifiers
    // after .bfs(). Match the counting strategy and its BFS event instead.
    @_disfavoredOverload
    @available(*, unavailable, message: "Append '.recordingAllPredecessors()' to BFS to keep tied paths. Attach observers afterward.")
    public func allShortestPaths<A: ShortestPathCountAlgorithm<Self>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: A
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] where A.Event == BreadthFirstSearch<Self>.Event {
        fatalError("unavailable")
    }

    @_disfavoredOverload
    @available(*, unavailable, message: "Append '.recordingAllPredecessors()' to BFS to keep tied paths. Attach observers afterward.")
    public func allShortestPaths<A: ShortestPathCountAlgorithm<Self>>(
        from source: VertexDescriptor,
        until condition: @escaping (VertexDescriptor) -> Bool,
        using algorithm: A
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] where A.Event == BreadthFirstSearch<Self>.Event {
        fatalError("unavailable")
    }
}

extension LazyGraphQueries where Base.VertexDescriptor: Hashable {
    @_disfavoredOverload
    @available(*, unavailable, message: "Append '.recordingAllPredecessors()' to BFS to keep tied paths. Attach observers afterward.")
    public func allShortestPaths<A: ShortestPathCountAlgorithm<Base>>(
        from source: Base.VertexDescriptor,
        to destination: Base.VertexDescriptor,
        using algorithm: A
    ) -> LazyAlgorithmResults<GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>, A.Event> where A.Event == BreadthFirstSearch<Base>.Event {
        fatalError("unavailable")
    }
}

extension ContextualBreadthFirstSearch {
    @available(*, unavailable, message: "To keep tied paths, use an endpoint rule with '.allowingTraversal { from, to in ... }' or filter the graph first.")
    public func recordingAllPredecessors() -> AllPredecessors<Graph, Event> {
        fatalError("unavailable")
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // Use the forward strategies only to diagnose calls missing incoming edges
    // or a weight. The available overloads still construct two-way searches.
    extension ShortestPathAlgorithm {
        @_disfavoredOverload
        @available(
            *,
            unavailable,
            message: "Use '.bfs()' for outgoing edges only. With a vertex list, call 'indexingIncomingEdges()' to search from both ends."
        )
        public static func bidirectionalBFS<G>() -> Self where Self == BreadthFirstSearch<G> {
            fatalError("unavailable")
        }

        @_disfavoredOverload
        @available(
            *,
            unavailable,
            message: "Use '.dijkstra(weight:)' for outgoing edges only. With a vertex list, call 'indexingIncomingEdges()' to search from both ends."
        )
        public static func bidirectionalDijkstra<G, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self where Self == Dijkstra<G, W> {
            fatalError("unavailable")
        }

        @_disfavoredOverload
        @available(
            *,
            unavailable,
            message: "Supply nonnegative costs with '.bidirectionalDijkstra(weight:)'. For outgoing edges only, use '.dijkstra(weight:)'."
        )
        public static func bidirectionalDijkstra<G>() -> Self where Self == Dijkstra<G, UInt> {
            fatalError("unavailable")
        }
    }
#endif
