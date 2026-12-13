import OrderedCollections

extension TraversalAlgorithm {
    /// Visits vertices depth first in the requested order.
    @inlinable
    public static func dfs<Graph>(order: DFSOrder<Graph> = .preorder) -> Self where Self == DFSTraversal<Graph> {
        .init(order: order)
    }
}

/// A depth-first traversal that collects ordered vertices and examined edges.
/// With ``DFSRevisitPolicy/whenShallower``, it collects each vertex once and
/// the tree edges used to discover or reopen vertices.
public struct DFSTraversal<Graph: IncidenceGraph>: TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
    /// The events published by the underlying search.
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// The order in which the traversal lists vertices.
    public let order: DFSOrder<Graph>
    @usableFromInline var base = DFSSearch<Graph>()

    /// Creates a traversal with the specified vertex order.
    @inlinable
    public init(order: DFSOrder<Graph>) {
        self.order = order
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        var copy = self
        copy.base = base.allowingTraversal(predicate)
        return copy
    }

    /// Collects vertices and edges from a fresh search starting at the source.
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
        let buffer = SharedBuffer<Graph.VertexDescriptor>()
        var iterator = base.orderedIterator(from: source, in: graph, order: order, buffer: buffer, observation: collector.followed(by: observation))
        while iterator.advance() != nil {}
        let vertices = reopens ? Array(OrderedSet(buffer.elements)) : buffer.elements
        return TraversalResult(vertices: vertices, edges: edges)
    }
}

extension DFSTraversal: AlgorithmObserving {}
