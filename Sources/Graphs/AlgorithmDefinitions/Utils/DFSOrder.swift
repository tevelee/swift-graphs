/// A configuration for depth-first search traversal order.
///
/// DFSOrder allows customizing the order in which vertices are visited during
/// depth-first search traversal. This is useful for implementing different
/// traversal strategies like preorder, postorder, and inorder.
public struct DFSOrder<Graph: IncidenceGraph> where Graph.VertexDescriptor: Hashable {
    @usableFromInline
    enum Mode {
        case events((Graph, @escaping (Graph.VertexDescriptor) -> Void) -> AlgorithmObservation<DepthFirstSearch<Graph>.Event>)
        case inorder((Graph, Graph.VertexDescriptor) -> (left: Graph.EdgeDescriptor?, right: Graph.EdgeDescriptor?))
    }

    @usableFromInline let mode: Mode

    @usableFromInline init(mode: Mode) { self.mode = mode }

    /// Creates an observer for each traversal. Call `emit` to yield each vertex in order.
    @inlinable
    public init(
        makeObservation: @escaping (Graph, @escaping (Graph.VertexDescriptor) -> Void) -> AlgorithmObservation<DepthFirstSearch<Graph>.Event>
    ) {
        mode = .events(makeObservation)
    }
}

extension DFSOrder {
    /// Yields each vertex when it is discovered, before its descendants.
    @inlinable
    public static var preorder: DFSOrder {
        DFSOrder { _, emit in
            .init { event in
                if case .vertexDiscovered(let vertex) = event {
                    emit(vertex)
                }
            }
        }
    }

    /// Yields each vertex when it is finished, after its descendants.
    @inlinable
    public static var postorder: DFSOrder {
        DFSOrder { _, emit in
            .init { event in
                if case .vertexFinished(let vertex) = event {
                    emit(vertex)
                }
            }
        }
    }
}

extension DFSOrder where Graph: BinaryIncidenceGraph {
    /// Explores the left position, emits the vertex, then explores the right.
    /// A missing, rejected or already visited child contributes no subtree.
    /// Positions take precedence over the graph's outgoing iteration order.
    @inlinable
    public static var inorder: DFSOrder {
        DFSOrder(mode: .inorder { graph, vertex in graph.binaryEdges(of: vertex) })
    }
}
