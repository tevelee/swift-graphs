extension SearchTreeAlgorithm
where SearchSequence: SettledSearch, SearchSequence.SearchedGraph == Graph, Graph.EdgeDescriptor: Equatable {
    /// Indexes visits in settlement order, with one final incoming edge per non-root vertex.
    ///
    /// A strategy can adopt this implementation when it settles the source first
    /// and each other vertex once, after its parent. An expansion budget can
    /// leave vertices with tentative costs. Those vertices stay outside the tree.
    /// No vertex list or second pass over outgoing edges is needed.
    public func searchTree(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Graph>? {
        guard !graph.hasRunOut else { return nil }
        var rows = TreeRows<Graph.VertexDescriptor, Graph.EdgeDescriptor>()
        var started = false
        for visit in search(from: source, in: graph, observation: observation) {
            guard !graph.hasRunOut, visit.origin == source else { return nil }
            let vertex = visit.currentVertex
            if !started {
                guard vertex == source, visit.settledPredecessor == nil else { return nil }
                started = true
                continue
            }
            guard let edge = visit.settledPredecessor, graph.destination(of: edge) == vertex,
                let parent = graph.source(of: edge)
            else { return nil }
            rows.append(from: parent, to: vertex, via: edge)
        }
        guard started, !graph.hasRunOut else { return nil }
        return IndexedRootedTree(base: graph, root: source, rows: rows)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraSearch: SearchTreeAlgorithm where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Equatable {}
    extension UniformCostSearchAlgorithm: SearchTreeAlgorithm where Graph.EdgeDescriptor: Equatable {}
    extension DialShortestDistances: SearchTreeAlgorithm where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Equatable {}
#endif
