import OrderedCollections

extension TraversalAlgorithm {
    /// Visits vertices depth first in the requested order.
    @_disfavoredOverload
    @inlinable
    public static func dfs<Graph>(order: DepthFirstOrder<Graph> = .preorder) -> Self where Self == OrderedDepthFirstSearch<Graph> {
        .init(order: order)
    }

    /// The same strategy as `dfs(order:)`, spelled out.
    @_disfavoredOverload
    @inlinable
    public static func depthFirst<Graph>(order: DepthFirstOrder<Graph> = .preorder) -> Self where Self == OrderedDepthFirstSearch<Graph> {
        .init(order: order)
    }
}

extension OrderedDepthFirstSearch: TraversalAlgorithm {
    /// Collects vertices in the configured order, keeping the first occurrence on reopening.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        guard !graph.hasRunOut else { return .init(vertices: [], edges: []) }
        var edges: [Graph.EdgeDescriptor] = []
        let collector: AlgorithmObservation<Event>?
        let reopens = base.reopeningDepth != nil
        if reopens {
            collector = .init { event in
                if case .treeEdgeTraversed(let edge) = event { edges.append(edge) }
            }
        } else if case .inorder = order.mode {
            collector = .init { event in
                if case .edgeExamined(let edge) = event { edges.append(edge) }
            }
        } else {
            // Event-based orders can use the examined rows directly.
            collector = nil
        }
        var emitted: [Graph.VertexDescriptor] = []
        var iterator = base.orderedIterator(
            from: source,
            in: graph,
            order: order,
            emit: { emitted.append($0) },
            observation: collector?.followed(by: observation) ?? observation
        )
        if collector == nil { iterator.forest.traversalRows = [] }
        while iterator.advance() != nil {}
        guard !graph.hasRunOut else { return .init(vertices: [], edges: []) }
        if reopens {
            let cancellation = iterator.forest.cancellation
            if cancellation.enabled {
                var unique = OrderedSet<Graph.VertexDescriptor>(minimumCapacity: emitted.count)
                for vertex in emitted {
                    unique.append(vertex)
                    guard !cancellation.hasRunOut else { return .init(vertices: [], edges: []) }
                }
                emitted = unique.elements
            } else {
                emitted = OrderedSet(emitted).elements
            }
        }
        return TraversalResult(vertices: emitted, edges: collector == nil ? iterator.forest.traversalEdges : edges)
    }
}

extension DepthFirstSearch: TraversalAlgorithm {
    /// Collects a preorder traversal with this search's policies and budgets.
    /// The lazy search itself yields snapshots on finishing each vertex.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        var ordered = OrderedDepthFirstSearch<Graph>(order: .preorder)
        ordered.base = self
        return ordered.traverse(from: source, in: graph, observation: observation)
    }
}
