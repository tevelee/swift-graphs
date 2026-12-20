/// A graph wrapper that caches each vertex's edge computation on first access.
///
/// Unlike `CacheInOutEdges` (which eagerly pre-populates at initialisation), `MemoizedGraph`
/// defers computation and records each result the first time a vertex is queried. Subsequent
/// queries for the same vertex are served from the cache without calling the underlying graph.
///
/// This is most useful when wrapping a `LazyIncidenceGraph` whose edge closure is expensive
/// and the same vertices are visited repeatedly during an algorithm run.
///
/// If incoming and outgoing rows have the same edges in the same order with
/// opposite orientations, an undirected view can supply both from one read.
/// If the source rows may be single-pass, composing filters, selections,
/// reversals and outgoing orderings keeps the input needed for the other
/// direction until both have been evaluated or the entry expires.
/// Listing or counting edges of an induced subgraph uses the cached rows.
/// Even after sorting, listing keeps the original selection order until the
/// vertex is evicted or the cache is invalidated. Independent edge lists
/// still come from the base graph.
/// A filtered endpoint lookup can stop at its first match. With a
/// single-pass input, a later traversal replays the prefix and resumes
/// the same row. Reversing the view changes which direction reads that
/// row. Independent incoming and outgoing sequences stay separate.
///
/// Once a filtered or sorted row is cached, lookup records endpoints as
/// it visits them. A repeated lookup can reuse the first match. Other
/// targets are searched in row order without rereading known endpoints.
/// A queried row of degree d uses up to O(d) extra space, released with the row.
///
/// The cache uses reference storage so copies of the wrapper share the same warm cache.
/// The cache is **not** thread-safe; use a single instance per execution context.
public struct MemoizedGraph<Base: IncidenceGraph> where Base.VertexDescriptor: Hashable {
    /// The underlying graph whose edge computations are being memoized.
    public let base: Base

    @usableFromInline
    final class Cache {
        // A base reader can invalidate through another copy before it returns.
        @inlinable var revision: UInt { rowVersion.revision }
        @usableFromInline typealias Row = CachedRow<Base.VertexDescriptor, Base.EdgeDescriptor>
        // A lookup can reuse a dictionary index only until a row changes.
        @usableFromInline typealias RowVersion = (revision: UInt, change: UInt)
        // A nested query may read another row while a key is being inserted.
        // Do not publish a second row without its matching recency entry.
        @usableFromInline var writing = false
        @usableFromInline var rowVersion: RowVersion = (0, 0)
        @usableFromInline var outgoing: [Base.VertexDescriptor: Row] = [:] {
            didSet { rowVersion.change &+= 1 }
        }
        @usableFromInline var incoming: [Base.VertexDescriptor: Row] = [:] {
            didSet { rowVersion.change &+= 1 }
        }
        @usableFromInline var adjacent: [Base.VertexDescriptor: [Base.VertexDescriptor]] = [:]
        @usableFromInline var binary: [Base.VertexDescriptor: (left: Base.EdgeDescriptor?, right: Base.EdgeDescriptor?)] = [:]
        @usableFromInline let capacity: Int?
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline let capture: IncidenceCapture
        @usableFromInline let readSelection: SelectionReader<Base>?
        @inlinable var keepsListing: Bool { readSelection != nil }
        @usableFromInline var pending: [Base.VertexDescriptor: IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>] = [:]
        @usableFromInline var interrupted: [Base.VertexDescriptor: IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>] = [:]
        @usableFromInline let projectsAdjacency = (Base.self as? any CachedAdjacency.Type)?.derivesNeighbors == true
        @usableFromInline let sharesRows = Base.self is any ReversibleIncidenceRows.Type
        @usableFromInline let lookup: MemoizedEdgeLookup?
        @usableFromInline var recency: BoundedCache<Base.VertexDescriptor, Void>?
        @usableFromInline let readBinary: BinaryRowReader<Base>?

        @inlinable init(capacity: Int? = nil) {
            if let capacity { precondition(capacity >= 0) }
            let paired = needsIncidenceCapture(Base.self)
            readSelection = capacity == 0 ? nil : selectionReader(for: Base.self)
            var binary: BinaryRowReader<Base>?
            lookup = MemoizedEdgeLookup(Base.self, capacity: capacity, projectsRows: paired || readSelection != nil, binary: &binary)
            readBinary = binary
            cancellation = lookup?.cancellation ?? GraphCancellation(Base.self)
            if paired {
                capture = .paired
            } else if readSelection != nil {
                capture = .outgoing
            } else if let lookup, lookup.isLazy || lookup.cancellation.enabled {
                capture = lookup.usesIncomingRow ? .incoming : .outgoing
            } else {
                capture = .none
            }
            self.capacity = capacity
        }

        // Check the opt-in before probing the other dictionary. Open the type
        // only for a hit so the compiler can specialize the whole row conversion.
        @inlinable
        func oppositeRow(at vertex: Base.VertexDescriptor, fromIncoming: Bool) -> [Base.EdgeDescriptor]? {
            func reverse<G: ReversibleIncidenceRows>(_ type: G.Type, _ edges: [Base.EdgeDescriptor]) -> [Base.EdgeDescriptor]? {
                guard let typed = edges as? [G.EdgeDescriptor] else { return nil }
                return typed.map(\.opposite) as? [Base.EdgeDescriptor]
            }
            guard sharesRows else { return nil }
            let rows = fromIncoming ? incoming : outgoing
            guard let edges = rows[vertex]?.edges, let type = Base.self as? any ReversibleIncidenceRows.Type else { return nil }
            return reverse(type, edges)
        }

        // A lookup can come directly from this graph or through a new
        // snapshot. Both advance the same endpoint prefix and recency order.
        @inlinable @inline(__always)
        func lookupEndpoints(at vertex: Base.VertexDescriptor, incoming isIncoming: Bool) -> RowEndpoints<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            // Hashing or comparing a vertex can change the cache. Read a snapshot
            // and release it before installing endpoints in the live dictionary.
            @inline(__always)
            func retainedRow(version: RowVersion) -> (Dictionary<Base.VertexDescriptor, Row>.Index, Row)? {
                let rows = isIncoming ? incoming : outgoing
                guard let slot = rows.index(forKey: vertex) else { return nil }
                if let capacity, capacity > 1, version == rowVersion { refreshLookup(of: vertex, version: version) }
                return (slot, rows.values[slot])
            }
            var version = rowVersion
            guard var (slot, hit) = retainedRow(version: version) else { return nil }
            if case .queried(let endpoints) = hit, capacity == nil { return endpoints }
            // A nested read can change a different row. Locate this one again
            // so it keeps its progress and recency if it survived. Try once
            // since a key can perform another read on every hash.
            if version != rowVersion, version.revision == revision {
                let current = rowVersion
                if let retained = retainedRow(version: current) {
                    (slot, hit) = retained
                    version = current
                }
            }
            return hit.endpoints { row in
                guard version == rowVersion else { return }
                if isIncoming { incoming.values[slot] = row } else { outgoing.values[slot] = row }
            }
        }

        // Find the slot before borrowing the recency list for mutation.
        // A callback in the second hash can also evict this entry.
        @usableFromInline
        func refreshLookup(of vertex: Base.VertexDescriptor, version: RowVersion) {
            let positions = recency?.positions
            guard let index = positions?[vertex], version == rowVersion else { return }
            recency?.touch(at: index)
        }

        // A lookup or a cancelled query may have read only a prefix.
        // Retain the reader, never an incomplete result.
        // A callback may have invalidated or filled the entry in the meantime.
        @inlinable
        func retainInput(_ reader: IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>?, at vertex: Base.VertexDescriptor, revision: UInt) {
            guard let reader, revision == self.revision, capacity != 0 else { return }
            if retained(pending, at: vertex) != nil { return }
            if capture.includes(incoming: false), hasRow(outgoing, at: vertex) { return }
            if capture.includes(incoming: true), hasRow(incoming, at: vertex) { return }
            guard revision == self.revision else { return }
            touch(vertex)
            store(reader, at: vertex, in: \.pending, revision: revision)
        }

        // Probe by value so key callbacks can replace the live dictionary.
        @inlinable
        func hasRow(_ rows: [Base.VertexDescriptor: Row], at vertex: Base.VertexDescriptor) -> Bool {
            rows[vertex] != nil
        }

        // A key can cancel the task during a hit or while storing a complete
        // row. Suppress the result for this caller without losing the row.
        @inlinable @inline(__always)
        func readRow<Value>(or empty: Value, _ read: (UInt) -> Value) -> Value {
            guard !cancellation.hasRunOut else { return empty }
            let value = read(revision)
            return cancellation.hasRunOut ? empty : value
        }

        // A vertex hash or comparison can invalidate this cache or evict
        // a row. Finish the read from a snapshot. Only refresh a vertex
        // that is still in the recency order after the key callbacks.
        @inlinable @inline(__always)
        func retained<Value>(_ rows: [Base.VertexDescriptor: Value], at vertex: Base.VertexDescriptor) -> Value? {
            guard let capacity, capacity > 1 else { return rows[vertex] }
            let version = rowVersion
            guard let hit = rows[vertex] else { return nil }
            if version == rowVersion { refreshLookup(of: vertex, version: version) }
            if version != rowVersion, version.revision == revision {
                refreshLookup(of: vertex, version: rowVersion)
            }
            return hit
        }

        @inlinable
        func neighbors(of vertex: Base.VertexDescriptor) -> [Base.VertexDescriptor]? {
            retained(adjacent, at: vertex)
        }

        // A hit in a one-entry cache is already the most recent vertex.
        @inlinable
        func refresh(_ vertex: Base.VertexDescriptor) {
            if let capacity, capacity > 1 { refreshLookup(of: vertex, version: rowVersion) }
        }

        // A hash or comparison can clear this cache even during insertion.
        // Move the dictionary out before a write so invalidate() has no
        // overlapping access. A clear gives the live dictionary to the next
        // revision, including any replacement installed by the callback.
        @inlinable @inline(__always)
        func store<Value>(
            _ value: Value?,
            at vertex: Base.VertexDescriptor,
            in path: ReferenceWritableKeyPath<Cache, [Base.VertexDescriptor: Value]>,
            revision: UInt
        ) {
            guard self.revision == revision, !writing else { return }
            writing = true
            var rows: [Base.VertexDescriptor: Value] = [:]
            swap(&rows, &self[keyPath: path])
            rows[vertex] = value
            if self.revision == revision {
                swap(&rows, &self[keyPath: path])
                writing = false
            }
        }

        @inlinable
        func touch(_ vertex: Base.VertexDescriptor) {
            if capacity != nil, !writing { updateRecency(of: vertex) }
        }

        // Before the second distinct vertex, every row has the same key.
        // Borrow it from the first nonempty dictionary, including a reader
        // that stopped before producing a complete row.
        private var soleVertex: Base.VertexDescriptor? {
            if !outgoing.isEmpty { return outgoing.keys[outgoing.startIndex] }
            if !incoming.isEmpty { return incoming.keys[incoming.startIndex] }
            if !adjacent.isEmpty { return adjacent.keys[adjacent.startIndex] }
            if !binary.isEmpty { return binary.keys[binary.startIndex] }
            if !pending.isEmpty { return pending.keys[pending.startIndex] }
            if !interrupted.isEmpty { return interrupted.keys[interrupted.startIndex] }
            return nil
        }

        // Hashing or comparing either key can invalidate the cache. Build
        // the order locally and publish it only to the original revision.
        @usableFromInline
        func recordUse(of vertex: Base.VertexDescriptor, capacity: Int, revision: UInt) -> Base.VertexDescriptor? {
            var order: BoundedCache<Base.VertexDescriptor, Void>
            if let existing = recency {
                recency = nil
                order = existing
            } else {
                guard let first = soleVertex, first != vertex, self.revision == revision else { return nil }
                if capacity == 1 { return first }
                order = BoundedCache(capacity: capacity)
                order.insert((), for: first)
                guard self.revision == revision else { return nil }
            }
            let expired = order.insert((), for: vertex)
            if self.revision == revision {
                recency = order
                // Binary positions and adjacency can reuse a recency slot
                // without changing either incidence dictionary.
                if expired != nil { rowVersion.change &+= 1 }
            }
            return expired
        }

        @inlinable @inline(__always)
        func remove<Value>(
            _ vertex: Base.VertexDescriptor,
            revision: UInt,
            from path: ReferenceWritableKeyPath<Cache, [Base.VertexDescriptor: Value]>
        ) -> (key: Base.VertexDescriptor, value: Value)? {
            guard self.revision == revision else { return nil }
            var rows: [Base.VertexDescriptor: Value] = [:]
            swap(&rows, &self[keyPath: path])
            let removed = rows.index(forKey: vertex).map { rows.remove(at: $0) }
            if self.revision == revision { swap(&rows, &self[keyPath: path]) }
            return removed
        }

        // A removed key or edge can read another row from its deinitializer.
        // Keep both alive until every representation of the vertex is gone.
        @inlinable
        func evictMultipleRows(_ vertex: Base.VertexDescriptor, revision: UInt) {
            let outgoingEntry = outgoing.isEmpty ? nil : remove(vertex, revision: revision, from: \.outgoing)
            let incomingEntry = incoming.isEmpty ? nil : remove(vertex, revision: revision, from: \.incoming)
            if !adjacent.isEmpty || !binary.isEmpty || !pending.isEmpty || !interrupted.isEmpty {
                evictProjections(vertex, revision: revision)
            }
            withExtendedLifetime(outgoingEntry) {}
            withExtendedLifetime(incomingEntry) {}
        }

        @usableFromInline @inline(never)
        func evictProjections(_ vertex: Base.VertexDescriptor, revision: UInt) {
            let adjacentEntry = adjacent.isEmpty ? nil : remove(vertex, revision: revision, from: \.adjacent)
            let binaryEntry = binary.isEmpty ? nil : remove(vertex, revision: revision, from: \.binary)
            let pendingEntry = pending.isEmpty ? nil : remove(vertex, revision: revision, from: \.pending)
            let interruptedEntry = interrupted.isEmpty ? nil : remove(vertex, revision: revision, from: \.interrupted)
            withExtendedLifetime(adjacentEntry) {}
            withExtendedLifetime(binaryEntry) {}
            withExtendedLifetime(pendingEntry) {}
            withExtendedLifetime(interruptedEntry) {}
        }

        // Let clients specialize row removal for their descriptors. Keep the
        // recency index and uncommon projection cleanup outside that path.
        @inlinable
        func updateRecency(of vertex: Base.VertexDescriptor) {
            guard let capacity, capacity > 0 else { return }
            let revision = self.revision
            writing = true
            recordAndEvict(vertex, capacity: capacity, revision: revision)
            if self.revision == revision { writing = false }
        }

        // Release the recency index's copy of the key before allowing another
        // write. Its deinitializer can read the graph even when the row is empty.
        @inlinable @inline(never)
        func recordAndEvict(_ vertex: Base.VertexDescriptor, capacity: Int, revision: UInt) {
            guard let expired = recordUse(of: vertex, capacity: capacity, revision: revision),
                self.revision == revision
            else { return }
            evictRows(expired, revision: revision)
        }

        // Keep removal temporaries off the path that only refreshes recency.
        @inlinable @inline(never)
        func evictRows(_ expired: Base.VertexDescriptor, revision: UInt) {
            if incoming.isEmpty, adjacent.isEmpty, binary.isEmpty, pending.isEmpty, interrupted.isEmpty {
                // A deinitializer may read a surviving row. Restore the dictionary
                // before releasing either part of the entry. Avoid forming an
                // optional key-value pair on this common path.
                var rows: [Base.VertexDescriptor: Row] = [:]
                swap(&rows, &outgoing)
                if let index = rows.index(forKey: expired) {
                    let removed = rows.remove(at: index)
                    if self.revision == revision { swap(&rows, &outgoing) }
                    withExtendedLifetime(removed) {}
                } else if self.revision == revision {
                    swap(&rows, &outgoing)
                }
            } else {
                evictMultipleRows(expired, revision: revision)
            }
        }
    }

    @usableFromInline
    let cache: Cache

    // Hashing or comparing a missing key can invalidate this cache. A
    // nested read (for example, loading edges for adjacency) must then
    // use its own storage so it cannot evict or refill the new entries.
    @inlinable
    func graphForMiss(since revision: UInt) -> Self {
        revision == cache.revision ? self : Self(base)
    }

    @inlinable
    func pendingProjection(at vertex: Base.VertexDescriptor, incoming: Bool) -> IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        guard cache.capture.includes(incoming: incoming), cache.capacity != 0 else { return nil }
        let pending = cache.pending
        return pending[vertex] ?? projection(at: vertex)
    }

    // Keep the concrete filter visible to the optimizer across both a cold
    // lookup and a cold traversal. Paired views still share both directions.
    @inlinable
    func projection(at vertex: Base.VertexDescriptor) -> IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        func open<G: ArrayRowFilter>(_ graph: G) -> IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            guard let key = vertex as? G.VertexDescriptor, let reader = graph.arrayReader(at: key) else { return nil }
            return reader as? IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>
        }
        if let reader = cache.readSelection?(base, vertex) { return reader }
        if cache.capture == .outgoing, let view = base as? any ArrayRowFilter, let reader = open(view) { return reader }
        return projectedReader(at: vertex)
    }

    @usableFromInline
    func projectedReader(at vertex: Base.VertexDescriptor) -> IncidenceReader<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        base.pairedRowReader(at: vertex) ?? directedRowReader(base, at: vertex)
    }

    /// Creates a memoized wrapper around `base`.
    @inlinable
    public init(_ base: Base) {
        self.base = base
        self.cache = Cache()
    }

    fileprivate init(_ base: Base, capacity: Int) {
        self.base = base
        self.cache = Cache(capacity: capacity)
    }

    /// Clears cached edges and adjacent vertices, forcing recomputation on the next access.
    /// Any read already in progress may finish but cannot refill the cache.
    @inlinable
    public func invalidate() {
        // Releasing an edge or vertex can call back into this graph. Keep
        // every old row alive until those reads can see only the new revision.
        let previous = (
            cache.outgoing, cache.incoming, cache.adjacent, cache.binary,
            cache.pending, cache.interrupted, cache.recency
        )
        cache.rowVersion.revision &+= 1
        cache.writing = false
        cache.outgoing.removeAll()
        cache.incoming.removeAll()
        cache.adjacent.removeAll()
        cache.binary.removeAll()
        cache.pending.removeAll()
        cache.interrupted.removeAll()
        if cache.capacity != nil { cache.recency = nil }
        withExtendedLifetime(previous) {}
    }
}

// MARK: - Graph

extension MemoizedGraph: Graph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
}

// MARK: - IncidenceGraph

extension MemoizedGraph: IncidenceGraph {
    public typealias OutgoingEdges = [Base.EdgeDescriptor]

    @inlinable
    public func outgoingEdges(of vertex: Base.VertexDescriptor) -> [Base.EdgeDescriptor] {
        cache.readRow(or: []) { revision in
            if let hit = cache.retained(cache.outgoing, at: vertex) { return hit.edges }
            return loadOutgoingEdges(of: vertex, revision: revision)
        }
    }

    @inlinable
    func loadOutgoingEdges(of vertex: Base.VertexDescriptor, revision: UInt) -> [Base.EdgeDescriptor] {
        if revision != cache.revision { return Self(base).outgoingEdges(of: vertex) }
        let reader = pendingProjection(at: vertex, incoming: false)
        let projected: OutgoingEdges? = cache.readBinary?(self, vertex) ?? reader?(false, cache.cancellation)
        let edges: OutgoingEdges =
            projected ?? cache.oppositeRow(at: vertex, fromIncoming: true)
            ?? (cache.cancellation.enabled || !cache.interrupted.isEmpty ? independentRow(at: vertex, incoming: false) : nil)
            ?? (cache.cancellation.enabled && cache.projectsAdjacency ? checkedOutgoingRow(of: vertex) : Array(base.outgoingEdges(of: vertex)))
        guard !cache.cancellation.hasRunOut else {
            cache.retainInput(reader, at: vertex, revision: revision)
            return []
        }
        if revision == cache.revision && cache.capacity != 0 {
            cache.touch(vertex)
            cache.store(.plain(edges), at: vertex, in: \.outgoing, revision: revision)
            if let reader {
                let keep = cache.keepsListing || (cache.capture == .paired && !cache.hasRow(cache.incoming, at: vertex))
                cache.store(keep ? reader : nil, at: vertex, in: \.pending, revision: revision)
            }
        }
        return edges
    }

    @inlinable
    public func source(of edge: Base.EdgeDescriptor) -> Base.VertexDescriptor? {
        base.source(of: edge)
    }

    @inlinable
    public func destination(of edge: Base.EdgeDescriptor) -> Base.VertexDescriptor? {
        base.destination(of: edge)
    }

    @inlinable
    public func outDegree(of vertex: Base.VertexDescriptor) -> Int {
        outgoingEdges(of: vertex).count
    }
}

// MARK: - BidirectionalGraph

extension MemoizedGraph: BidirectionalGraph where Base: BidirectionalGraph {
    public typealias IncomingEdges = [Base.EdgeDescriptor]

    @inlinable
    public func incomingEdges(of vertex: Base.VertexDescriptor) -> [Base.EdgeDescriptor] {
        cache.readRow(or: []) { revision in
            if let hit = cache.retained(cache.incoming, at: vertex) { return hit.edges }
            return loadIncomingEdges(of: vertex, revision: revision)
        }
    }

    @inlinable
    func loadIncomingEdges(of vertex: Base.VertexDescriptor, revision: UInt) -> [Base.EdgeDescriptor] {
        // A key callback may have cleared the cache. An interrupted read
        // must not install its cursor in the replacement cache.
        if revision != cache.revision { return Self(base).incomingEdges(of: vertex) }
        let reader = pendingProjection(at: vertex, incoming: true)
        let projected: IncomingEdges? = reader?(true, cache.cancellation)
        let edges: IncomingEdges =
            projected ?? cache.oppositeRow(at: vertex, fromIncoming: false)
            ?? (cache.cancellation.enabled || !cache.interrupted.isEmpty ? independentRow(at: vertex, incoming: true) : nil)
            ?? Array(base.incomingEdges(of: vertex))
        guard !cache.cancellation.hasRunOut else {
            cache.retainInput(reader, at: vertex, revision: revision)
            return []
        }
        if revision == cache.revision && cache.capacity != 0 {
            cache.touch(vertex)
            cache.store(.plain(edges), at: vertex, in: \.incoming, revision: revision)
            if let reader {
                let keep = cache.keepsListing || (cache.capture == .paired && !cache.hasRow(cache.outgoing, at: vertex))
                cache.store(keep ? reader : nil, at: vertex, in: \.pending, revision: revision)
            }
        }
        return edges
    }

    @inlinable
    public func inDegree(of vertex: Base.VertexDescriptor) -> Int {
        incomingEdges(of: vertex).count
    }
}

// MARK: - VertexListGraph

extension MemoizedGraph: VertexListGraph where Base: VertexListGraph {
    public typealias Vertices = Base.Vertices

    @inlinable
    public func vertices() -> Base.Vertices { base.vertices() }

    @inlinable
    public var vertexCount: Int { base.vertexCount }
}

// MARK: - EdgeListGraph

extension MemoizedGraph: EdgeListGraph where Base: EdgeListGraph {
    public typealias Edges = Base.Edges

    @inlinable
    public func edges() -> Base.Edges { selectedEdges() ?? base.edges() }

    @inlinable
    public var edgeCount: Int { cache.cancellation.readCount(selectedEdges()?.count ?? base.edgeCount) ?? 0 }
}

// MARK: - AdjacencyGraph

extension MemoizedGraph: AdjacencyGraph {
    public typealias AdjacentVertices = [Base.VertexDescriptor]

    @inlinable
    func projectedNeighbors(in row: [EdgeDescriptor]) -> [VertexDescriptor] {
        if cache.cancellation.enabled {
            return Array(IncidenceVertices(in: self, row: row, endpoint: destination))
        }
        var vertices: [VertexDescriptor] = []
        vertices.reserveCapacity(row.count)
        for edge in row {
            if let neighbor = destination(of: edge) { vertices.append(neighbor) }
        }
        return vertices
    }

    @inlinable
    func resolveNeighbors(in row: [EdgeDescriptor], of vertex: VertexDescriptor, revision: UInt) -> [VertexDescriptor] {
        let vertices: [VertexDescriptor]
        if cache.projectsAdjacency, let inner = base as? any CachedAdjacency {
            func retained<G: CachedAdjacency>(_ graph: G) -> [VertexDescriptor]? {
                // Cast the array as a whole. An element-wise cast can copy the row.
                guard let query = vertex as? G.VertexDescriptor, let edges = (row as Any) as? [G.EdgeDescriptor] else { return nil }
                return graph.retainedNeighbors(of: query, matching: edges, checked: cache.cancellation.enabled) as? [VertexDescriptor]
            }
            vertices = retained(inner) ?? projectedNeighbors(in: row)
        } else {
            vertices = projectedNeighbors(in: row)
        }
        return saveNeighbors(vertices, of: vertex, revision: revision, derivedFrom: row)
    }

    /// Caches the base graph's adjacency sequence, including its order and multiplicity.
    /// Without direct adjacency access, resolves and caches the destinations of the outgoing edges on first request.
    /// Each cache retains the row used to derive its neighbors, even if an inner cache later evicts that row.
    @inlinable
    public func adjacentVertices(of vertex: Base.VertexDescriptor) -> [Base.VertexDescriptor] {
        cache.readRow(or: []) { revision in
            if let hit = cache.neighbors(of: vertex) { return hit }
            return loadNeighbors(of: vertex, revision: revision)
        }
    }

    @inlinable
    func loadNeighbors(of vertex: VertexDescriptor, revision: UInt) -> [VertexDescriptor] {
        // Open the base's optional conformance on runtimes predating constrained existential casts.
        func neighbors<G: AdjacencyGraph>(_ graph: G) -> [VertexDescriptor]? {
            guard let query = vertex as? G.VertexDescriptor else { return nil }
            return Array(graph.adjacentVertices(of: query)) as? [VertexDescriptor]
        }
        if !cache.projectsAdjacency, let graph = base as? any AdjacencyGraph, let neighbors = neighbors(graph) {
            return saveNeighbors(neighbors, of: vertex, revision: revision)
        }
        // Retain the edges before borrowing a projection. Each cache
        // can evict this vertex independently.
        let row = graphForMiss(since: revision).outgoingEdges(of: vertex)
        guard !cache.cancellation.hasRunOut else { return [] }
        return resolveNeighbors(in: row, of: vertex, revision: revision)
    }

    @inlinable
    func saveNeighbors(
        _ vertices: [VertexDescriptor],
        of vertex: VertexDescriptor,
        revision: UInt,
        derivedFrom row: [EdgeDescriptor]? = nil
    ) -> [VertexDescriptor] {
        guard !cache.cancellation.hasRunOut else { return [] }
        if revision == cache.revision && cache.capacity != 0 {
            // An endpoint callback can evict and reload the vertex while we resolve the row.
            if let row, cache.capacity != nil, !cache.retains(row, at: vertex) { return vertices }
            cache.touch(vertex)
            cache.store(vertices, at: vertex, in: \.adjacent, revision: revision)
        }
        return vertices
    }
}

// MARK: - EdgeLookupGraph

extension MemoizedGraph: EdgeLookupGraph where Base: EdgeLookupGraph {
    @inlinable @inline(__always)
    public func edge(from source: Base.VertexDescriptor, to destination: Base.VertexDescriptor) -> Base.EdgeDescriptor? {
        guard let lookup = cache.lookup else { return base.edge(from: source, to: destination) }
        if lookup.usesIncomingRow {
            return rowEdge(at: destination, matching: source, using: lookup, incoming: true)
        }
        return rowEdge(at: source, matching: destination, using: lookup, incoming: false)
    }

    @inlinable
    func rowEdge(at vertex: VertexDescriptor, matching target: VertexDescriptor, using lookup: MemoizedEdgeLookup, incoming: Bool) -> EdgeDescriptor? {
        let cancellation = lookup.cancellation
        guard !cancellation.hasRunOut else { return nil }
        let revision = cache.revision
        let endpoints: RowEndpoints<VertexDescriptor, EdgeDescriptor>
        if let hit = cache.lookupEndpoints(at: vertex, incoming: incoming) {
            endpoints = hit
        } else if lookup.isLazy {
            if let find = cache.retained(cache.pending, at: vertex)?.lookup {
                let match = find(target, cancellation)
                return cancellation.hasRunOut ? nil : match
            }
            guard let reader = projection(at: vertex), let find = reader.lookup else {
                if incoming { return base.edge(from: target, to: vertex) }
                return base.edge(from: vertex, to: target)
            }
            let edge = find(target, cancellation)
            cache.retainInput(reader, at: vertex, revision: revision)
            return cancellation.hasRunOut ? nil : edge
        } else {
            // Sorting materializes the entire row, but only the prefix up
            // to the first match needs endpoint reads.
            guard let edges = graphForMiss(since: revision).orderedRow(at: vertex, incoming: incoming),
                !cancellation.hasRunOut
            else { return nil }
            endpoints = RowEndpoints(edges)
            // A callback may have invalidated the cache during the sort.
            if revision == cache.revision {
                if incoming {
                    cache.store(.queried(endpoints), at: vertex, in: \.incoming, revision: revision)
                } else {
                    cache.store(.queried(endpoints), at: vertex, in: \.outgoing, revision: revision)
                }
            }
        }
        if incoming {
            return endpoints.firstMatch(at: target, cancellation: cancellation, endpoint: base.source)
        }
        return endpoints.firstMatch(at: target, cancellation: cancellation, endpoint: base.destination)
    }

    @inlinable
    func orderedRow(at vertex: VertexDescriptor, incoming: Bool) -> [EdgeDescriptor]? {
        guard incoming else { return outgoingEdges(of: vertex) }
        // Reversal swaps the query endpoints while preserving the original tie order.
        func row<G: BidirectionalGraph>(_ graph: G) -> [EdgeDescriptor]? {
            guard let key = vertex as? G.VertexDescriptor else { return nil }
            return graph.incomingEdges(of: key) as? [EdgeDescriptor]
        }
        guard let graph = self as? any BidirectionalGraph else { return nil }
        return row(graph)
    }
}

// MARK: - PropertyGraph

extension MemoizedGraph: VertexPropertyGraph where Base: VertexPropertyGraph {
    public typealias VertexProperties = Base.VertexProperties

    @inlinable
    public subscript(vertex: VertexDescriptor) -> VertexProperties { base[vertex] }
}

extension MemoizedGraph: EdgePropertyGraph where Base: EdgePropertyGraph {
    public typealias EdgeProperties = Base.EdgeProperties

    @inlinable
    public subscript(edge: EdgeDescriptor) -> EdgeProperties { base[edge] }
}

// MARK: - Factory

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Retains rows for at most this many vertices. Zero disables caching.
    /// Evicts the least recently accessed vertex, including all its representations.
    /// Updating the recency of a vertex takes expected amortized constant time.
    public func memoized(capacity: Int) -> MemoizedGraph<Self> {
        MemoizedGraph(self, capacity: capacity)
    }

    /// Caches incidence rows by vertex across searches. Use `memoized(capacity:)` to limit retained rows.
    /// To reuse an actual search, call `settledPaths()` on a BFS, Dijkstra or uniform-cost sequence instead.
    @inlinable
    public func memoized() -> MemoizedGraph<Self> {
        MemoizedGraph(self)
    }
}

extension MemoizedGraph: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    @inlinable
    public var exposesBothIncidences: Bool { selectionSymmetry() }
}

extension MemoizedGraph: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

extension MemoizedGraph: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Lazy binary trees and mirrored forests reuse this pair for outgoing
    /// traversal. Other graphs can list the positions in a different order.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        cache.readRow(or: (nil, nil)) { revision in
            if let hit = cache.retained(cache.binary, at: vertex) { return hit }
            return loadBinaryEdges(of: vertex, revision: revision)
        }
    }

    @inlinable
    func loadBinaryEdges(of vertex: VertexDescriptor, revision: UInt) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        let pair = base.binaryEdges(of: vertex)
        if revision == cache.revision && cache.capacity != 0 && !cache.cancellation.hasRunOut {
            cache.touch(vertex)
            cache.store(pair, at: vertex, in: \.binary, revision: revision)
        }
        return pair
    }

    /// Returns the cached left position, loading both on a miss.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { binaryEdges(of: vertex).left }

    /// Returns the cached right position, loading both on a miss.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { binaryEdges(of: vertex).right }
}

// An array already holds the whole row. Retain it once, even when the
// producer is single-pass, and evaluate predicates only up to the match.
@usableFromInline
protocol ArrayRowFilter: IncidenceGraph where VertexDescriptor: Hashable {
    func arrayReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>?
}

extension FilteredGraphView: ArrayRowFilter where VertexDescriptor: Hashable, Base.OutgoingEdges == [Base.EdgeDescriptor] {
    @usableFromInline
    func orderedInput(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        materializesOrderedRows(Base.self) ? directedRowReader(base, at: vertex) : nil
    }

    @inlinable
    func arrayReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        guard inputs == nil, !cancellation.enabled else { return nil }
        var view = self
        view.inputs = Inputs()
        if let read = orderedInput(at: vertex) {
            // Preserve the reader across a cancelled sort and retry.
            view.inputs?.prefix = { _, _, policy in
                let row = read(false, policy)
                return { index in index < row.count ? row[index] : nil }
            }
        } else {
            var saved: [EdgeDescriptor]?
            view.inputs?.prefix = { vertex, _, _ in
                let row = saved ?? base.outgoingEdges(of: vertex)
                saved = row
                return { index in index < row.count ? row[index] : nil }
            }
        }
        return .init(lookup: view.matchingEdge(at: vertex)) { _, cancellation in
            if cancellation.enabled { return Array(view.checkedView().outgoingEdges(of: vertex)) }
            return Array(view.outgoingEdges(of: vertex))
        }
    }
}
