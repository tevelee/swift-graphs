/// A configuration for depth-first search traversal order.
///
/// DFSOrder allows customizing the order in which vertices are visited during
/// depth-first search traversal. This is useful for implementing different
/// traversal strategies like preorder, postorder, and inorder.
public struct DFSOrder<Graph: IncidenceGraph> where Graph.VertexDescriptor: Hashable {
    @usableFromInline
    let makeObservation: (Graph, @escaping (Graph.VertexDescriptor) -> Void) -> AlgorithmObservation<DepthFirstSearch<Graph>.Event>

    /// Creates an observer for each traversal. Call `emit` to yield each vertex in order.
    @inlinable
    public init(
        makeObservation: @escaping (Graph, @escaping (Graph.VertexDescriptor) -> Void) -> AlgorithmObservation<DepthFirstSearch<Graph>.Event>
    ) {
        self.makeObservation = makeObservation
    }
}

extension DFSOrder {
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
    @inlinable
    public static var inorder: DFSOrder {
        DFSOrder { graph, emit in
            var emitted = Set<Graph.VertexDescriptor>()
            var parent = SparsePropertyMap<Graph.VertexDescriptor, Graph.VertexDescriptor>()

            func emitOnce(_ v: Graph.VertexDescriptor) {
                if emitted.insert(v).inserted {
                    emit(v)
                }
            }

            return .init { event in
                switch event {
                    case .vertexDiscovered(let vertex):
                        if graph.leftNeighbor(of: vertex) == nil {
                            emitOnce(vertex)
                        }
                    case .treeEdgeTraversed(let edge):
                        if let parentVertex = graph.source(of: edge),
                            let child = graph.destination(of: edge)
                        {
                            parent[child] = parentVertex
                        }
                    case .vertexFinished(let vertex):
                        if let parentVertex = parent[vertex],
                            let leftChild = graph.leftNeighbor(of: parentVertex),
                            leftChild == vertex
                        {
                            emitOnce(parentVertex)
                        }
                    default:
                        break
                }
            }
        }
    }
}
