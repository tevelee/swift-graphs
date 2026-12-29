// Swift 5.10 cannot convert the identity key path to a lazy map transform.
@inlinable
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
@usableFromInline
struct SharedIncidenceRows<Vertex, Edge> {
    @usableFromInline typealias Read = (Vertex, GraphCancellation) -> LazyMapSequence<[Edge], Edge>
    var opposite: ((Edge) -> Edge)?
    @usableFromInline let outgoing: Read
    @usableFromInline let incoming: Read

    func reversed() -> Self {
        .init(opposite: opposite, outgoing: incoming, incoming: outgoing)
    }

    // A copy may replay a row under a different cancellation policy. Cache
    // completed values only, and check the caller before opening the source.
    static func memoizing(_ read: @escaping (Vertex, GraphCancellation) -> [Edge]) -> Read where Vertex: Hashable {
        let values = cachedValues(read)
        return { values($0, $1).lazy.map(unchangedIncidence) }
    }

    fileprivate static func cachedValues(_ read: @escaping (Vertex, GraphCancellation) -> [Edge]) -> (Vertex, GraphCancellation) -> [Edge]
    where Vertex: Hashable {
        var saved: [Vertex: [Edge]] = [:]
        return { vertex, cancellation in
            guard !cancellation.hasRunOut else { return [] }
            if let hit = saved[vertex] { return hit }
            let values = read(vertex, cancellation)
            guard !cancellation.hasRunOut else { return [] }
            saved[vertex] = values
            return values
        }
    }
}

protocol PairedIncidenceSource: BidirectionalGraph, UndirectedIncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: OrientedIncidence {
    // Let an existing filter combine its predicates with a vertex restriction.
    // Always building another view would recheck every visible incidence.
    var filtersOnlyEdges: Bool { get }
    // A saved path result owns complete rows. Live caches may also need
    // to recover an interrupted lookup before the row is complete.
    static var canFlipSavedRows: Bool { get }
    associatedtype RestrictedRows: PairedIncidenceSource
    where RestrictedRows.VertexDescriptor == VertexDescriptor, RestrictedRows.EdgeDescriptor == EdgeDescriptor
    func filterVertices(where predicate: @escaping (VertexDescriptor) -> Bool) -> RestrictedRows

    /// Capture just one vertex. Each view projects its own direction on demand.
    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>
    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    func pairedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>? {
        func capture<G: PairedIncidenceSource>(_ graph: G) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>? {
            graph.sharedRows() as? SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
        }
        guard let paired = self as? any PairedIncidenceSource else { return nil }
        return capture(paired)
    }

    func pairedRowReader(at vertex: VertexDescriptor, needsLookup: Bool = true) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        func open<G: PairedIncidenceSource>(_ graph: G) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
            guard let key = vertex as? G.VertexDescriptor else { return nil }
            return graph.reader(at: key, needsLookup: needsLookup) as? IncidenceReader<VertexDescriptor, EdgeDescriptor>
        }
        guard let paired = self as? any PairedIncidenceSource else { return nil }
        return open(paired)
    }
}

extension PairedIncidenceSource {
    func reader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        reader(at: vertex, needsLookup: true)
    }

    var filtersOnlyEdges: Bool { false }
    static var canFlipSavedRows: Bool { Self.self is any ReversibleIncidenceRows.Type }

    fileprivate func reversibleReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        .init(read: reversibleProjection(at: vertex))
    }
}

extension UndirectedGraphView: PairedIncidenceSource where VertexDescriptor: Hashable {
    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        reversibleReader(at: vertex)
    }

    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        let opposite: (EdgeDescriptor) -> EdgeDescriptor = { .init(base: $0.base, flipped: !$0.flipped) }
        let row = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>.cachedValues { vertex, cancellation in
            if cancellation.enabled { return Array(CancellableGraphView(base: self).outgoingEdges(of: vertex)) }
            return Array(outgoingEdges(of: vertex))
        }
        return .init(
            opposite: opposite,
            outgoing: { row($0, $1).lazy.map(unchangedIncidence) },
            incoming: { row($0, $1).lazy.map(opposite) }
        )
    }
}

extension ReversedGraphView: PairedIncidenceSource where Base: PairedIncidenceSource {
    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        let read = base.reader(at: vertex, needsLookup: needsLookup)
        return .init(lookup: read.lookup) { incoming, cancellation in read(!incoming, cancellation) }
    }

    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        base.sharedRows().reversed()
    }
}

protocol ForwardingIncidenceRows: PairedIncidenceSource {
    associatedtype Base: PairedIncidenceSource where Base.VertexDescriptor == VertexDescriptor, Base.EdgeDescriptor == EdgeDescriptor
    var base: Base { get }
}

extension ForwardingIncidenceRows {
    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        base.reader(at: vertex, needsLookup: needsLookup)
    }

    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        base.sharedRows()
    }
}

extension CancellableGraphView: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {
    // A nested selection can build its prefix before the first projected read.
    // Start from the checked input so that prefix observes cancellation too.
    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        readingBase.reader(at: vertex, needsLookup: needsLookup)
    }
}

extension ComputedEdgePropertyGraph: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension ComputedVertexPropertyGraph: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}
extension BipartiteGraphView: ForwardingIncidenceRows, PairedIncidenceSource where Base: PairedIncidenceSource {}

extension MemoizedGraph: PairedIncidenceSource where Base: PairedIncidenceSource {
    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        if cache.sharesRows { return reversibleReader(at: vertex) }
        return snapshotReader(at: vertex, makeReader: base.reader)
    }

    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        let rows = cache.capture == .paired ? nil : base.sharedRows()
        let read = capture(only: nil, source: rows, makeReader: base.reader).read
        return .init(
            opposite: rows?.opposite,
            outgoing: { read($0, false, $1).lazy.map(unchangedIncidence) },
            incoming: { read($0, true, $1).lazy.map(unchangedIncidence) }
        )
    }

}

extension MemoizedGraph {
    func snapshotReader(
        at vertex: VertexDescriptor,
        fixedIncoming: Bool? = nil,
        makeReader: @escaping (VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>
    ) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        lazy var snapshot = capture(only: vertex, source: nil, makeReader: makeReader)
        let lookup = IncidenceLookup<VertexDescriptor, EdgeDescriptor> { _, target, cancellation, _ in
            .answer(snapshot.lookup(target, cancellation))
        }
        var reader = IncidenceReader<VertexDescriptor, EdgeDescriptor>(lookup: lookup) { incoming, cancellation in
            snapshot.read(vertex, fixedIncoming ?? incoming, cancellation)
        }
        if fixedIncoming != true, !cache.keepsListing {
            reader.order = .init(read: nil) { snapshot.startListing($0) }
        }
        return reader
    }

    // A pending reader can outlive the cancellation scope that warmed it.
    // Keep the snapshot, but take the policy from each call.
    private func capture(
        only vertex: VertexDescriptor?,
        source rows: SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>?,
        makeReader: @escaping (VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>
    ) -> (
        read: (VertexDescriptor, Bool, GraphCancellation) -> [EdgeDescriptor],
        lookup: (VertexDescriptor, GraphCancellation) -> EdgeDescriptor?,
        startListing: (GraphCancellation) -> ((Int) -> EdgeDescriptor?)?
    ) {
        // Whole-graph snapshots retain all previously read rows. A single
        // vertex acquires its rows on first use, when we know whether the
        // caller needs an endpoint lookup or just a traversal.
        var outgoing = vertex == nil ? cache.outgoing : [:]
        var incoming = vertex == nil ? cache.incoming : [:]
        var pending = vertex == nil ? cache.pending : [:]
        let revision = cache.revision

        func retained(_ vertex: VertexDescriptor, incoming isIncoming: Bool, forLookup: Bool = false) -> Cache.Row? {
            if let saved = isIncoming ? incoming[vertex] : outgoing[vertex] { return saved }
            guard cache.revision == revision else { return nil }
            // A key callback can clear or replace the inner cache. Capture
            // the opposite row and its cursor before the first live probe.
            // Leave the lookup row free to install its endpoint index.
            let opposite = isIncoming ? cache.outgoing : cache.incoming
            let readers = cache.pending
            let hit: Cache.Row?
            if forLookup {
                hit = cache.lookupEndpoints(at: vertex, incoming: isIncoming).map { .queried($0) }
            } else {
                let rows = isIncoming ? cache.incoming : cache.outgoing
                hit = rows[vertex]
            }
            // The opposite direction may already have consumed the only
            // input, even on a miss. Keep it across inner eviction.
            let other = opposite[vertex]
            if let row = isIncoming ? hit : other { incoming[vertex] = row }
            if let row = isIncoming ? other : hit { outgoing[vertex] = row }
            if cache.capture == .paired, let reader = readers[vertex] { pending[vertex] = reader }
            return hit
        }

        func projectionForSnapshot(_ vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
            if let reader = pending[vertex] { return reader }
            let readers = cache.pending
            if cache.revision == revision, let reader = readers[vertex] { return reader }
            if let reader = cache.readSelection?(base, vertex) { return reader }
            return makeReader(vertex)
        }

        // Listing must share the same prefix as lookup and traversal. Keep
        // the cursor in the snapshot even if the inner cache evicts this row.
        func startListing(_ cancellation: GraphCancellation) -> ((Int) -> EdgeDescriptor?)? {
            guard let vertex, !cancellation.hasRunOut else { return nil }
            if let hit = retained(vertex, incoming: false) {
                if cache.revision == revision { _ = cache.retained(cache.outgoing, at: vertex) }
                return streamIncidences(hit.edges)
            }
            let reader = projectionForSnapshot(vertex)
            guard let next = reader.startListing?(cancellation) else { return nil }
            pending[vertex] = reader
            cache.retainInput(reader, at: vertex, revision: revision)
            return next
        }

        // An outer cache may keep this vertex after the inner cache evicts
        // it. Both lookup and traversal must use the same snapshot.
        func lookup(_ target: VertexDescriptor, _ cancellation: GraphCancellation) -> EdgeDescriptor? {
            guard let vertex, !cancellation.hasRunOut else { return nil }
            if let order = cache.lookup, let hit = retained(vertex, incoming: order.usesIncomingRow, forLookup: true) {
                let endpoints = hit.endpoints { row in
                    if order.usesIncomingRow { incoming[vertex] = row } else { outgoing[vertex] = row }
                }
                return endpoints.firstMatch(at: target, cancellation: cancellation, endpoint: order.usesIncomingRow ? base.source : base.destination)
            }
            let reader = projectionForSnapshot(vertex)
            let edge = reader.lookup?(target, cancellation)
            pending[vertex] = reader
            cache.retainInput(reader, at: vertex, revision: revision)
            return edge
        }

        func read(_ vertex: VertexDescriptor, _ isIncoming: Bool, _ cancellation: GraphCancellation) -> [EdgeDescriptor] {
            guard !cancellation.hasRunOut else { return [] }
            let row: Cache.Row
            if let hit = retained(vertex, incoming: isIncoming) {
                row = hit
            } else if let rows {
                if let opposite = rows.opposite, let other = retained(vertex, incoming: !isIncoming) {
                    row = .plain(other.edges.map(opposite))
                } else {
                    row = .plain(Array(isIncoming ? rows.incoming(vertex, cancellation) : rows.outgoing(vertex, cancellation)))
                }
            } else {
                let reader = projectionForSnapshot(vertex)
                row = .plain(reader(isIncoming, cancellation))
                guard !cancellation.hasRunOut else {
                    pending[vertex] = reader
                    cache.retainInput(reader, at: vertex, revision: revision)
                    return []
                }
                if isIncoming { incoming[vertex] = row } else { outgoing[vertex] = row }
                let missingDirection = cache.capture == .paired && (incoming[vertex] == nil || outgoing[vertex] == nil)
                pending[vertex] = cache.keepsListing || missingDirection ? reader : nil
            }
            guard !cancellation.hasRunOut else { return [] }
            if cache.revision == revision && cache.capacity != 0 {
                cache.touch(vertex)
                if cache.capture == .paired {
                    // After eviction, restore both the evaluated direction and
                    // whatever the other direction still needs.
                    if let row = incoming[vertex] { cache.store(row, at: vertex, in: \.incoming, revision: revision) }
                    if let row = outgoing[vertex] { cache.store(row, at: vertex, in: \.outgoing, revision: revision) }
                    cache.store(pending[vertex], at: vertex, in: \.pending, revision: revision)
                } else {
                    if isIncoming {
                        cache.store(row, at: vertex, in: \.incoming, revision: revision)
                    } else {
                        cache.store(row, at: vertex, in: \.outgoing, revision: revision)
                    }
                    if rows == nil { cache.store(pending[vertex], at: vertex, in: \.pending, revision: revision) }
                }
            }
            return row.edges
        }
        return (read, lookup, startListing)
    }
}

// Traversal retains only the original array. The first lookup adds
// endpoint storage to this entry, with the same lifetime as the row.
@usableFromInline
enum CachedRow<Vertex: Equatable, Edge> {
    case plain([Edge])
    case queried(RowEndpoints<Vertex, Edge>)

    @inlinable var edges: [Edge] {
        switch self {
            case .plain(let edges): return edges
            case .queried(let endpoints): return endpoints.row
        }
    }

    @inlinable
    func endpoints(install: (Self) -> Void) -> RowEndpoints<Vertex, Edge> {
        switch self {
            case .plain(let edges):
                let endpoints = RowEndpoints<Vertex, Edge>(edges)
                install(.queried(endpoints))
                return endpoints
            case .queried(let endpoints):
                return endpoints
        }
    }
}

// A materialized row has already checked membership. Keep endpoints in
// row order so earlier parallel edges always win, even after a later match.
@usableFromInline
struct RowEndpoints<Vertex: Equatable, Edge> {
    // A row uses either the buffer tail or the growable array in the header.
    // Only the first initialized slots in the tail own values. A negative
    // match means no first occurrence has been established yet.
    @usableFromInline
    struct Header {
        @usableFromInline let row: [Edge]
        @usableFromInline var values: [Vertex?] = []
        @usableFromInline var match = -1
        @usableFromInline var initialized = 0
        @usableFromInline var upperBound = Int.min

        @inlinable init(_ row: [Edge]) { self.row = row }
    }

    @usableFromInline
    final class Storage: ManagedBuffer<Header, Vertex?> {
        deinit {
            withUnsafeMutablePointers { cache, elements in
                _ = elements.deinitialize(count: cache.pointee.initialized)
            }
        }
    }

    @usableFromInline let storage: ManagedBuffer<Header, Vertex?>

    @inlinable init(_ row: [Edge]) {
        let capacity = row.count <= Self.inlineLimit ? row.count : 0
        // A heap-backed prefix has no tail elements, and Int? needs no
        // destruction. Only other inline prefixes need the custom deinit.
        if capacity == 0 || Vertex.self == Int.self {
            storage = ManagedBuffer<Header, Vertex?>.create(minimumCapacity: capacity) { _ in Header(row) }
        } else {
            storage = Storage.create(minimumCapacity: capacity) { _ in Header(row) }
        }
    }

    // Limit both slot count and bytes reserved on the first query. Larger
    // rows use the array and reserve more space only as the prefix grows.
    @inlinable static var inlineLimit: Int { min(128, 2_048 / MemoryLayout<Vertex?>.stride) }

    @inlinable var row: [Edge] { storage.header.row }

    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    @inline(__always)
    func firstMatch(
        at target: Vertex,
        cancellation: GraphCancellation,
        endpoint: (Edge) -> Vertex?
    ) -> Edge? {
        // A comparison can reenter this row. Only exclude the position
        // we actually compared, even if a nested query changes the hint.
        let match = cancellation.enabled ? -1 : storage.withUnsafeMutablePointerToHeader { $0.pointee.match }
        if match >= 0 {
            let hit: Edge? = storage.withUnsafeMutablePointers { cache, values in
                let previous = cache.pointee.initialized > 0 ? values[match] : cache.pointee.values[match]
                return previous == target ? cache.pointee.row[match] : nil
            }
            if let hit { return hit }
        }
        if cancellation.enabled {
            return search(target, excluding: match, cancellation: GraphCancellation(enabled: true), endpoint: endpoint)
        }
        return search(target, excluding: match, cancellation: GraphCancellation(enabled: false), endpoint: endpoint)
    }

    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    @inline(__always)
    func search(_ target: Vertex, excluding match: Int, cancellation: GraphCancellation, endpoint: (Edge) -> Vertex?) -> Edge? {
        return storage.withUnsafeMutablePointers { cache, elements in
            let inline = cache.pointee.row.count <= Self.inlineLimit
            let start = inline ? cache.pointee.initialized : cache.pointee.values.count
            // When the previous match ended the known prefix, it just
            // failed the comparison above. Search only earlier positions.
            var end = match >= 0 && match == start - 1 ? match : start
            // An integer above every cached endpoint cannot match in the
            // prefix. The row can still contain duplicates or run out of order.
            if Vertex.self == Int.self, let key = target as? Int, key > cache.pointee.upperBound {
                end = 0
            }
            if !cancellation.enabled {
                let found =
                    inline
                    ? UnsafeBufferPointer(start: elements, count: end).firstIndex(of: target)
                    : cache.pointee.values[..<end].firstIndex(of: target)
                if let found {
                    cache.pointee.match = found
                    return cache.pointee.row[found]
                }
            } else {
                for position in 0 ..< end {
                    guard !cancellation.hasRunOut else { return nil }
                    let vertex = inline ? elements[position] : cache.pointee.values[position]
                    if vertex == target { return cancellation.hasRunOut ? nil : cache.pointee.row[position] }
                }
            }
            let row = cache.pointee.row
            if start == row.count { return nil }
            if !inline, start == 0 { cache.pointee.values.reserveCapacity(min(32, row.count)) }
            // Invalidate before any callback can extend the prefix. Restore a
            // tighter bound only for a single new match, so longer scans never
            // need to compute a maximum per edge.
            let previousBound = cache.pointee.upperBound
            cache.pointee.upperBound = Int.max
            var uninterrupted = true
            for position in start ..< row.count {
                guard !cancellation.hasRunOut else { return nil }
                let edge = row[position]
                let known = inline ? cache.pointee.initialized : cache.pointee.values.count
                let vertex = position < known ? (inline ? elements[position] : cache.pointee.values[position]) : endpoint(edge)
                guard !cancellation.hasRunOut else { return nil }
                let found = vertex == target
                guard !cancellation.hasRunOut else { return nil }
                // A nested query can extend this prefix during either callback.
                let count = inline ? cache.pointee.initialized : cache.pointee.values.count
                if position == count {
                    // The prefix never shrinks, and the tail has space for
                    // every edge when inline storage is selected.
                    if inline {
                        elements.advanced(by: position).initialize(to: vertex)
                        cache.pointee.initialized += 1
                    } else {
                        cache.pointee.values.append(vertex)
                    }
                    if found, !cancellation.enabled, uninterrupted {
                        cache.pointee.match = position
                        if position == start, Vertex.self == Int.self, let key = target as? Int {
                            cache.pointee.upperBound = max(previousBound, key)
                        }
                    }
                } else {
                    uninterrupted = false
                }
                if found { return edge }
            }
            return nil
        }
    }
}

// A partial scan knows only the destinations already requested. After
// exhaustion it also knows which destinations are absent. A candidate
// found on the way to another target still needs its visibility check.
@usableFromInline
final class IncidenceLookup<Vertex: Hashable, Edge> {
    // Most successful prefix queries keep asking for one destination. Keep
    // that match directly until a second destination needs an index.
    @usableFromInline var single: (target: Vertex, edge: Edge)?
    @usableFromInline var matches: [Vertex: Edge] = [:]
    @usableFromInline var complete = false
    // A hidden endpoint, interrupted scan or nested reader can return nil
    // without proving that this row has been exhausted.
    @usableFromInline
    enum Result {
        case answer(Edge?)
        case exhausted
    }

    @usableFromInline typealias Candidate = (Vertex, Edge) -> Bool
    @usableFromInline let resolve: (IncidenceLookup, Vertex, GraphCancellation, Candidate) -> Result

    @inlinable init(_ resolve: @escaping (IncidenceLookup, Vertex, GraphCancellation, Candidate) -> Result) {
        self.resolve = resolve
    }

    @inlinable
    func remember(_ edge: Edge, for target: Vertex, cancellation: GraphCancellation) {
        if let single {
            matches[single.target] = single.edge
            guard !cancellation.hasRunOut else { return }
            self.single = nil
        } else if !cancellation.enabled && matches.isEmpty {
            single = (target, edge)
            return
        }
        matches[target] = edge
    }

    @inlinable
    func callAsFunction(_ target: Vertex, _ cancellation: GraphCancellation) -> Edge? {
        guard !cancellation.hasRunOut else { return nil }
        if let single {
            let hit = single.target == target
            guard !cancellation.hasRunOut else { return nil }
            if hit { return single.edge }
        } else if let match = matches[target] {
            if !complete { return match }
        } else if complete {
            return nil
        }
        // Only a completed miss needs an index of every visible destination.
        // Keep ordinary candidates in row order until then. When cancellation
        // is enabled hashing itself can stop the scan at the current edge.
        var pending: [(Vertex, Edge)] = []
        var candidates: [Vertex: Edge] = [:]
        let result = resolve(self, target, cancellation) { other, edge in
            if other == target { return true }
            if !cancellation.enabled {
                if pending.last?.0 != other { pending.append((other, edge)) }
            } else if !cancellation.hasRunOut, candidates[other] == nil, !cancellation.hasRunOut {
                candidates[other] = edge
            }
            return false
        }
        switch result {
            case .answer(let edge): return edge
            case .exhausted:
                single = nil
                matches = cancellation.enabled ? candidates : Dictionary(pending, uniquingKeysWith: { first, _ in first })
                complete = true
                return nil
        }
    }
}

// A projection may hide or reorder one direction. Keep the unprojected
// input for this vertex until the other direction is requested or evicted.
@usableFromInline
struct IncidenceReader<Vertex: Hashable, Edge> {
    // When the original lookup can stop early, share the same prefix with
    // both directions. The caller supplies the other endpoint.
    @usableFromInline let lookup: IncidenceLookup<Vertex, Edge>?
    @usableFromInline let read: (Bool, GraphCancellation) -> [Edge]
    // Only selected rows need listing callbacks. Keep ordinary readers small
    // because every slot of the pending-row dictionary stores a reader.
    @usableFromInline
    final class Listing {
        typealias Read = (GraphCancellation) -> LazyMapSequence<[Edge], Edge>
        typealias Start = (GraphCancellation) -> ((Int) -> Edge?)?

        let read: Read?
        let start: Start?

        init(read: Read?, start: Start?) {
            self.read = read
            self.start = start
        }
    }

    @usableFromInline var order: Listing?
    var listing: Listing.Read? { order?.read }
    var startListing: Listing.Start? { order?.start }

    func streaming<Base>(
        _ view: FilteredGraphView<Base>,
        at vertex: Vertex,
        listing: Listing.Read? = nil
    ) -> Self
    where Base.VertexDescriptor == Vertex, Base.EdgeDescriptor == Edge {
        var reader = self
        reader.order = Listing(read: listing) { policy in
            if policy.enabled && !view.cancellation.enabled {
                return streamIncidences(view.checkedView().outgoingEdges(of: vertex))
            }
            return streamIncidences(view.outgoingEdges(of: vertex))
        }
        return reader
    }

    @inlinable init(
        lookup: IncidenceLookup<Vertex, Edge>? = nil,
        read: @escaping (Bool, GraphCancellation) -> [Edge]
    ) {
        self.lookup = lookup
        self.read = read
    }

    @inlinable func callAsFunction(_ incoming: Bool, _ cancellation: GraphCancellation) -> [Edge] {
        read(incoming, cancellation)
    }
}

// A paired view can derive both orientations from the same input.
// For independent rows only the direction used by lookup needs a cursor.
@usableFromInline
enum IncidenceCapture {
    case none, outgoing, incoming, paired

    @inlinable
    func includes(incoming: Bool) -> Bool {
        self == .paired || self == (incoming ? .incoming : .outgoing)
    }
}

@usableFromInline
func needsIncidenceCapture<G: Graph>(_ type: G.Type) -> Bool {
    if (type as? any SelectedRowListing.Type)?.capturesBothDirections == true { return true }
    return type is any PairedIncidenceSource.Type && !(type is any ReversibleIncidenceRows.Type) && !(type is any RepeatableIncidenceRows.Type)
}

// A collection can restart its iterator, but the graph might supply it only
// once. Skip retention only when the storage can reopen its incidence rows.
@usableFromInline
protocol RepeatableIncidenceRows {}
extension InlineGraph: RepeatableIncidenceRows {}
extension KeyedGraph: RepeatableIncidenceRows {}
extension AdjacencyMatrix: RepeatableIncidenceRows {}
extension IndexedEdgeStorage: RepeatableIncidenceRows {}
extension StorageBackedAdjacencyList: RepeatableIncidenceRows where EdgeStore: RepeatableIncidenceRows {}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph: RepeatableIncidenceRows {}
#endif

extension UndirectedGraphView: RepeatableIncidenceRows where Base: RepeatableIncidenceRows {}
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
