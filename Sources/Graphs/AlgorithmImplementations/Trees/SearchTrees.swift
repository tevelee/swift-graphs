import OrderedCollections

extension BreadthFirstSearch: SearchTreeAlgorithm where Graph.EdgeDescriptor: Equatable {}
extension ContextualBreadthFirstSearch: SearchTreeAlgorithm where Graph.EdgeDescriptor: Equatable {}

extension SearchTreeAlgorithm
where
    SearchSequence == BreadthFirstSearchVisits<Graph>, Event == BreadthFirstSearch<Graph>.Event,
    Graph.EdgeDescriptor: Equatable
{
    /// Collects each accepted first discovery, including the unexpanded frontier.
    @inlinable
    public func searchTree(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Graph>? {
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        var rows = TreeRows<Graph.VertexDescriptor, Graph.EdgeDescriptor>()
        var started = false
        while iterator.advance(
            recordingTies: false,
            onNextLevelEdge: { parent, child, edge in
                rows.append(from: parent, to: child, via: edge)
            }
        ) != nil { started = true }
        guard started, !graph.hasRunOut else { return nil }
        return IndexedRootedTree(base: graph, root: source, rows: rows)
    }
}

extension DepthFirstSearch: SearchTreeAlgorithm where Graph.EdgeDescriptor: Equatable {
    /// Indexes discoveries and finishes directly unless a shallower route may reopen a vertex.
    @inlinable
    public func searchTree(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Graph>? {
        guard budget.remaining != 0, !graph.hasRunOut else { return nil }
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        iterator.recordsResults = shouldTraverse != nil
        if reopeningDepth != nil {
            return iterator.reopenedTree(in: graph)
        }
        let tree = IndexedRootedTree(base: graph, root: source, matches: sameTreeEdge, next: { iterator.advance() })
        guard !graph.hasRunOut else { return nil }
        return tree
    }
}

extension DepthFirstSearchVisits.Iterator where Graph.EdgeDescriptor: Equatable {
    // Reparenting invalidates earlier subtree boundaries. Keep the final edge
    // for each child, resolving sibling order by first discovery.
    @inlinable
    mutating func reopenedTree(in graph: Graph) -> IndexedRootedTree<Graph>? {
        var parents = OrderedDictionary<Graph.VertexDescriptor, Graph.EdgeDescriptor>()
        while !graph.hasRunOut, let step = advance() {
            if case .discovered(let vertex, let edge?, _) = step {
                parents[vertex] = edge
            }
        }
        var rows = TreeRows<Graph.VertexDescriptor, Graph.EdgeDescriptor>()
        for (child, edge) in parents {
            guard !graph.hasRunOut, let parent = graph.source(of: edge), !graph.hasRunOut else { return nil }
            rows.append(from: parent, to: child, via: edge)
        }
        return IndexedRootedTree(base: graph, root: source, rows: rows)
    }
}
