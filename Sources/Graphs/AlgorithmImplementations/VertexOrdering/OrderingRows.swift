#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Share rows across ordering, coloring and community detection. Retain both orientations of a
    /// filtered undirected view, or build missing incoming rows in source order.
    @usableFromInline
    struct OrderingRows<Base: IncidenceGraph & VertexListGraph>: BidirectionalGraph, VertexListGraph where Base.VertexDescriptor: Hashable {
        @usableFromInline typealias VertexDescriptor = Base.VertexDescriptor
        @usableFromInline typealias EdgeDescriptor = Base.EdgeDescriptor
        @usableFromInline let base: Base
        private let cancellation = GraphCancellation(Base.self)
        private let rows: SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>

        private let listing: [VertexDescriptor]?

        @usableFromInline
        init(_ base: Base, listing supplied: [VertexDescriptor]? = nil) {
            self.base = base
            if let shared = base.pairedRows() {
                rows = shared
                listing = supplied
                return
            }
            let graph = base.memoized()
            func open<G: BidirectionalGraph>(_ graph: G) -> ((VertexDescriptor) -> [EdgeDescriptor])? {
                graph.incomingEdges(of:) as? (VertexDescriptor) -> [EdgeDescriptor]
            }
            let incoming: (VertexDescriptor) -> [EdgeDescriptor]
            if let native = graph as? any BidirectionalGraph, let read = open(native) {
                incoming = read
                listing = supplied
            } else {
                // Retain repeated positions for stable sorting but scan each outgoing row only once.
                let vertices = supplied ?? cancellation.collected(base.vertices())
                listing = vertices
                // A comparison-based order can finish (or cancel) without touching a single edge.
                var index: IncomingEdgeIndex<MemoizedGraph<Base>>?
                incoming = { vertex in
                    if let index { return index.incomingEdges(of: vertex) }
                    var scanned: Set<VertexDescriptor> = []
                    let built = graph.indexingIncomingEdges(from: vertices) { scanned.insert($0).inserted }
                    index = built
                    return built.incomingEdges(of: vertex)
                }
            }
            rows = .init(
                outgoing: { vertex, _ in graph.outgoingEdges(of: vertex).lazy.map(unchangedIncidence) },
                incoming: { vertex, _ in incoming(vertex).lazy.map(unchangedIncidence) }
            )
        }

        @usableFromInline var vertexCount: Int { listing?.count ?? base.vertexCount }
        @usableFromInline func vertices() -> AnySequence<VertexDescriptor> {
            if let listing { return AnySequence(listing) }
            return AnySequence(base.vertices())
        }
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
