import OrderedCollections

extension TraversalAlgorithm {
    /// Visits vertices depth first in the requested order.
    @_disfavoredOverload
    @inlinable
    public static func dfs<Graph>(order: DFSOrder<Graph> = .preorder) -> Self where Self == DFSTraversal<Graph> {
        .init(order: order)
    }
}

/// Compatibility name for the same strategy used by lazy searches.
public typealias DFSTraversal<Graph: IncidenceGraph> = DFSOrderedSearch<Graph> where Graph.VertexDescriptor: Hashable

extension DFSOrderedSearch: TraversalAlgorithm {
    /// Collects vertices in the configured order, keeping the first occurrence on reopening.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        var edges: [Graph.EdgeDescriptor] = []
        let collector: AlgorithmObservation<Event>
        let reopens = base.reopeningDepth != nil
        if reopens {
            collector = .init { event in
                if case .treeEdgeTraversed(let edge) = event { edges.append(edge) }
            }
        } else {
            collector = .init { event in
                if case .edgeExamined(let edge) = event { edges.append(edge) }
            }
        }
        var emitted: [Graph.VertexDescriptor] = []
        var iterator = base.orderedIterator(
            from: source,
            in: graph,
            order: order,
            emit: { emitted.append($0) },
            observation: collector.followed(by: observation)
        )
        while iterator.advance() != nil {}
        let vertices = reopens ? Array(OrderedSet(emitted)) : emitted
        return TraversalResult(vertices: vertices, edges: edges)
    }
}

extension DFSSearch: TraversalAlgorithm {
    /// Collects a preorder traversal with this search's policies and budgets.
    /// The lazy search itself yields snapshots on finishing each vertex.
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        var ordered = DFSOrderedSearch<Graph>(order: .preorder)
        ordered.base = self
        return ordered.traverse(from: source, in: graph, observation: observation)
    }
}
