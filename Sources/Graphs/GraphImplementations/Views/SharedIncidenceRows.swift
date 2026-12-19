// Swift 5.10 cannot convert the identity key path to a lazy map transform.
func unchangedIncidence<Edge>(_ edge: Edge) -> Edge { edge }

// These views preserve row order and membership in both directions. Merely
// having an oriented descriptor is not enough: filtering can split a pair
// and sorting outgoing edges need not change incoming order.
@usableFromInline
protocol ReversibleIncidenceRows: BidirectionalGraph where EdgeDescriptor: OrientedIncidence {}

extension UndirectedGraphView: ReversibleIncidenceRows {}
extension ReversedGraphView: ReversibleIncidenceRows where Base: ReversibleIncidenceRows {}
extension MemoizedGraph: ReversibleIncidenceRows where Base: ReversibleIncidenceRows {}
extension CancellableGraphView: ReversibleIncidenceRows where Base: ReversibleIncidenceRows {}
extension ComputedEdgePropertyGraph: ReversibleIncidenceRows where Base: ReversibleIncidenceRows {}
extension ComputedVertexPropertyGraph: ReversibleIncidenceRows where Base: ReversibleIncidenceRows {}
extension BipartiteGraphView: ReversibleIncidenceRows where Base: ReversibleIncidenceRows {}

// UndirectedGraphView reads the same underlying rows in both directions.
// Capture once, then orient each descriptor only when its iterator asks for it.
// An arbitrary UndirectedIncidenceGraph need not share this order or storage.
struct SharedIncidenceRows<Vertex, Edge> {
    var opposite: ((Edge) -> Edge)?
    let outgoing: (Vertex) -> LazyMapSequence<[Edge], Edge>
    let incoming: (Vertex) -> LazyMapSequence<[Edge], Edge>
}

protocol PairedIncidenceSource: BidirectionalGraph, UndirectedIncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: OrientedIncidence {
    /// Capture just one vertex. Each view projects its own direction on demand.
    func reader(at vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor>
    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
}

extension PairedIncidenceSource {
    fileprivate func reversibleReader(at vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor> {
        var original: [EdgeDescriptor]?
        return { incoming, cancellation in
            let edges = original ?? cancellation.collected(outgoingEdges(of: vertex))
            guard !cancellation.hasRunOut else { return [] }
            original = edges
            return incoming ? edges.map(\.opposite) : edges
        }
    }
}

extension UndirectedGraphView: PairedIncidenceSource where VertexDescriptor: Hashable {
    func reader(at vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor> {
        reversibleReader(at: vertex)
    }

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
    func reader(at vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor> {
        let read = base.reader(at: vertex)
        return { incoming, cancellation in read(!incoming, cancellation) }
    }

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
    func reader(at vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor> {
        base.reader(at: vertex)
    }

    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        base.sharedRows(cancellation: cancellation)
    }
}

extension CancellableGraphView: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension ComputedEdgePropertyGraph: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension ComputedVertexPropertyGraph: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension BipartiteGraphView: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}

extension MemoizedGraph: PairedIncidenceSource where Base: PairedIncidenceSource {
    func reader(at vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor> {
        if cache.sharesRows { return reversibleReader(at: vertex) }
        var snapshot: SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>?
        return { incoming, cancellation in
            let rows = snapshot ?? sharedRows(cancellation: cancellation, only: vertex)
            snapshot = rows
            return Array(incoming ? rows.incoming(vertex) : rows.outgoing(vertex))
        }
    }

    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        sharedRows(cancellation: cancellation, only: nil)
    }

    private func sharedRows(cancellation: GraphCancellation, only vertex: VertexDescriptor?) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        // A per-vertex reader must not copy or retain the entire cache.
        func snapshot<Value>(_ values: [VertexDescriptor: Value]) -> [VertexDescriptor: Value] {
            guard let vertex else { return values }
            guard let value = values[vertex] else { return [:] }
            return [vertex: value]
        }
        lazy var rows = base.sharedRows(cancellation: cancellation)
        // A previous query may already have consumed either orientation.
        // Snapshot hits so eviction cannot invalidate a retained row.
        var outgoing = snapshot(cache.outgoing)
        var incoming = snapshot(cache.incoming)
        var pending = snapshot(cache.pending)
        let revision = cache.revision

        func retained(_ vertex: VertexDescriptor, incoming isIncoming: Bool) -> [EdgeDescriptor]? {
            if let saved = isIncoming ? incoming[vertex] : outgoing[vertex] { return saved }
            // Another reader may have warmed this direction after the snapshot.
            // Retain that hit too, before a bounded cache can evict it.
            guard cache.revision == revision,
                let hit = isIncoming ? cache.incoming[vertex] : cache.outgoing[vertex]
            else { return nil }
            if let row = cache.incoming[vertex] { incoming[vertex] = row }
            if let row = cache.outgoing[vertex] { outgoing[vertex] = row }
            if cache.projectsRows { pending[vertex] = cache.pending[vertex] }
            return hit
        }

        func projectionForSnapshot(_ vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor>? {
            guard cache.projectsRows else { return nil }
            if let reader = pending[vertex] { return reader }
            if cache.revision == revision, let reader = cache.pending[vertex] { return reader }
            return projection(at: vertex)
        }

        func read(_ vertex: VertexDescriptor, incoming isIncoming: Bool) -> LazyMapSequence<[EdgeDescriptor], EdgeDescriptor> {
            guard !cancellation.hasRunOut else { return [].lazy.map(unchangedIncidence) }
            let values: [EdgeDescriptor]
            if let hit = retained(vertex, incoming: isIncoming) {
                values = hit
            } else if let reader = projectionForSnapshot(vertex) {
                values = reader(isIncoming, cancellation)
                guard !cancellation.hasRunOut else { return [].lazy.map(unchangedIncidence) }
                if isIncoming { incoming[vertex] = values } else { outgoing[vertex] = values }
                pending[vertex] = incoming[vertex] == nil || outgoing[vertex] == nil ? reader : nil
            } else if let opposite = rows.opposite, let other = retained(vertex, incoming: !isIncoming) {
                values = other.map(opposite)
            } else {
                values = Array(isIncoming ? rows.incoming(vertex) : rows.outgoing(vertex))
            }
            guard !cancellation.hasRunOut else { return [].lazy.map(unchangedIncidence) }
            if cache.revision == revision && cache.capacity != 0 {
                cache.touch(vertex)
                if cache.projectsRows {
                    // After eviction, restore both the evaluated direction and
                    // whatever the other direction still needs.
                    if let row = incoming[vertex] { cache.incoming[vertex] = row }
                    if let row = outgoing[vertex] { cache.outgoing[vertex] = row }
                    cache.pending[vertex] = pending[vertex]
                } else if isIncoming {
                    cache.incoming[vertex] = values
                } else {
                    cache.outgoing[vertex] = values
                }
            }
            return values.lazy.map(unchangedIncidence)
        }
        return .init(
            opposite: cache.projectsRows ? nil : rows.opposite,
            outgoing: { read($0, incoming: false) },
            incoming: { read($0, incoming: true) }
        )
    }
}

// A projection may hide or reorder one direction. Keep the unprojected
// input for this vertex until the other direction is requested or evicted.
@usableFromInline
typealias IncidenceReader<Edge> = (_ incoming: Bool, _ cancellation: GraphCancellation) -> [Edge]

@usableFromInline
func needsIncidenceCapture<G: Graph>(_ type: G.Type) -> Bool {
    type is any PairedIncidenceSource.Type && !(type is any ReversibleIncidenceRows.Type) && !(type is any RepeatableIncidenceRows.Type)
}

// A fresh collection iterator is cheaper than keeping an extra copy of
// each original row. Both source directions must support repeated reads.
private protocol RepeatableIncidenceRows {}
extension UndirectedGraphView: RepeatableIncidenceRows where Base.OutgoingEdges: Collection, Base.IncomingEdges: Collection {}
extension ReversedGraphView: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension MemoizedGraph: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension CancellableGraphView: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension ComputedEdgePropertyGraph: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension ComputedVertexPropertyGraph: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension BipartiteGraphView: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension OrderedIncidences: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension FilteredGraphView: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension InducedSubgraph: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
extension SelectedEdges: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
