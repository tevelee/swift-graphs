#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Retain the inputs shared by both orientations before an ordering reads
    /// either direction. A split filter may need a different subset of each.
    @usableFromInline
    struct OrderingRows<Base: IncidenceGraph & VertexListGraph>: BidirectionalGraph, VertexListGraph where Base.VertexDescriptor: Hashable {
        @usableFromInline typealias VertexDescriptor = Base.VertexDescriptor
        @usableFromInline typealias EdgeDescriptor = Base.EdgeDescriptor
        @usableFromInline let base: Base
        private let cancellation = GraphCancellation(Base.self)
        private let rows: SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>

        @usableFromInline
        init(_ base: Base) where Base: BidirectionalGraph {
            self.base = base
            func capture<G: PairedIncidenceSource>(_ graph: G) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>? {
                graph.sharedRows() as? SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
            }
            if let paired = base as? any PairedIncidenceSource, let shared = capture(paired) {
                rows = shared
            } else {
                let graph = base.memoized()
                rows = .init(
                    outgoing: { vertex, _ in graph.outgoingEdges(of: vertex).lazy.map(unchangedIncidence) },
                    incoming: { vertex, _ in graph.incomingEdges(of: vertex).lazy.map(unchangedIncidence) }
                )
            }
        }

        @usableFromInline var vertexCount: Int { base.vertexCount }
        @usableFromInline func vertices() -> Base.Vertices { base.vertices() }
        @usableFromInline func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
        @usableFromInline func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
        @usableFromInline func outgoingEdges(of vertex: VertexDescriptor) -> LazyMapSequence<[EdgeDescriptor], EdgeDescriptor> {
            rows.outgoing(vertex, cancellation)
        }
        @usableFromInline func incomingEdges(of vertex: VertexDescriptor) -> LazyMapSequence<[EdgeDescriptor], EdgeDescriptor> {
            rows.incoming(vertex, cancellation)
        }
    }

    extension OrderingRows: TaskCancellationView, TaskCancellableGraph where Base: TaskCancellableGraph {}

    extension OrderingRows: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
        @usableFromInline func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
        @usableFromInline var exposesBothIncidences: Bool { base.exposesBothIncidences }
    }
#endif
