extension SearchTreeAlgorithm
where SearchSequence: SettledSearch, SearchSequence.SearchedGraph == Graph, Graph.EdgeDescriptor: Equatable {
    /// Indexes visits in settlement order, with one final incoming edge per non-root vertex.
    ///
    /// A strategy can adopt this implementation when it settles the source first
    /// and each other vertex once, after its parent. An expansion budget can
    /// leave vertices with tentative costs. Those vertices stay outside the tree.
    /// No vertex list or second pass over outgoing edges is needed.
    @inlinable
    public func searchTree(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Graph>? {
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut else { return nil }
        var rows = TreeRows<Graph.VertexDescriptor, Graph.EdgeDescriptor>()
        var started = false
        for visit in search(from: source, in: graph, observation: observation) {
            guard !cancellation.hasRunOut, visit.origin == source else { return nil }
            let vertex = visit.currentVertex
            if !started {
                guard vertex == source, visit.settledPredecessor == nil else { return nil }
                started = true
                continue
            }
            guard let edge = visit.settledPredecessor,
                let parent = graph.predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation)
            else { return nil }
            rows.append(from: parent, to: vertex, via: edge)
        }
        guard started, !cancellation.hasRunOut else { return nil }
        return IndexedRootedTree(base: graph, root: source, rows: rows)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraSearch: SearchTreeAlgorithm where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Equatable {}
    extension UniformCostSearchAlgorithm: SearchTreeAlgorithm where Graph.EdgeDescriptor: Equatable {}
    extension DialShortestDistances: SearchTreeAlgorithm where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Equatable {}
#endif
