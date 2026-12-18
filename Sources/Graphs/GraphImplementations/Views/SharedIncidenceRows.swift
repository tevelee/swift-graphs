// Swift 5.10 cannot convert the identity key path to a lazy map transform.
func unchangedIncidence<Edge>(_ edge: Edge) -> Edge { edge }

// UndirectedGraphView reads the same underlying rows in both directions.
// Capture once, then orient each descriptor only when its iterator asks for it.
// An arbitrary UndirectedIncidenceGraph need not share this order or storage.
struct SharedIncidenceRows<Vertex, Edge> {
    var opposite: ((Edge) -> Edge)?
    let outgoing: (Vertex) -> LazyMapSequence<[Edge], Edge>
    let incoming: (Vertex) -> LazyMapSequence<[Edge], Edge>
}

protocol PairedIncidenceSource: BidirectionalGraph where VertexDescriptor: Hashable {
    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
}

extension UndirectedGraphView: PairedIncidenceSource where VertexDescriptor: Hashable {
    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        let opposite: (EdgeDescriptor) -> EdgeDescriptor = { .init(base: $0.base, flipped: !$0.flipped) }
        // A cancellation wrapper may sit outside this view. Carry its opt-in
        // down to the producer so a cancelled capture never populates the cache.
        let row = cancellation.enabled ? CancellableGraphView(base: self).memoized().outgoingEdges : memoized().outgoingEdges
        return .init(
            opposite: opposite,
            outgoing: { row($0).lazy.map(unchangedIncidence) },
            incoming: { row($0).lazy.map(opposite) }
        )
    }
}

extension ReversedGraphView: PairedIncidenceSource where Base: PairedIncidenceSource {
    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        let rows = base.sharedRows(cancellation: cancellation)
        return .init(opposite: rows.opposite, outgoing: rows.incoming, incoming: rows.outgoing)
    }
}

protocol ForwardingIncidenceRows: PairedIncidenceSource {
    associatedtype Base: PairedIncidenceSource where Base.VertexDescriptor == VertexDescriptor, Base.EdgeDescriptor == EdgeDescriptor
    var base: Base { get }
}

extension ForwardingIncidenceRows {
    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        base.sharedRows(cancellation: cancellation)
    }
}

extension CancellableGraphView: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension ComputedEdgePropertyGraph: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension ComputedVertexPropertyGraph: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension BipartiteGraphView: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}

extension MemoizedGraph: PairedIncidenceSource where Base: PairedIncidenceSource {
    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        let rows = base.sharedRows(cancellation: cancellation)
        // A previous query may already have consumed either orientation.
        // Snapshot hits so eviction cannot invalidate a retained row.
        let outgoing = cache.outgoing
        let incoming = cache.incoming
        return .init(
            opposite: rows.opposite,
            outgoing: { vertex in
                if let hit = outgoing[vertex] { return hit.lazy.map(unchangedIncidence) }
                if let hit = incoming[vertex], let opposite = rows.opposite { return hit.lazy.map(opposite) }
                return rows.outgoing(vertex)
            },
            incoming: { vertex in
                if let hit = incoming[vertex] { return hit.lazy.map(unchangedIncidence) }
                if let hit = outgoing[vertex], let opposite = rows.opposite { return hit.lazy.map(opposite) }
                return rows.incoming(vertex)
            }
        )
    }
}
