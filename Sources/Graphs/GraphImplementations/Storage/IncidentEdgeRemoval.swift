import OrderedCollections

extension EdgeStorage {
    @inlinable
    mutating func removeIncidentEdges<Properties: MutablePropertyMap>(of vertex: Vertex, properties: inout Properties)
    where Properties.Key == Edge, Properties.Value == EdgePropertyValues {
        // Preserve outgoing-then-incoming order and clear a loop's properties only once.
        let incident = UniqueElements(outgoingEdges(of: vertex)).storage.union(incomingEdges(of: vertex))
        // One removal shifts at most half of the table. Three never cost more than a rebuild.
        let compacted = incident.count > 3 && prefersCompacting(without: incident) && compactIncidentEdges(at: vertex, incident)
        for edge in incident {
            if !compacted { remove(edge: edge) }
            properties.removeValue(forKey: edge, defaultValue: .init())
        }
    }

    // Every removal from the ordered table shifts the edges on one side of it.
    // Rebuild the table once when that costs less than the separate shifts.
    // Inlinable because most vertices have few edges: clients that know the
    // storage type decide without the casts, which cost as much as the removals.
    @inlinable
    func prefersCompacting(without incident: OrderedSet<Edge>) -> Bool {
        guard let edges = incident as? OrderedSet<OrderedEdgeStorage<Vertex>.Edge> else { return false }
        if let indexed = self as? IndexedEdgeStorage<OrderedEdgeStorage<Vertex>> { return indexed._base.prefersRebuilding(without: edges) }
        if let ordered = self as? OrderedEdgeStorage<Vertex> { return ordered.prefersRebuilding(without: edges) }
        return false
    }

    @usableFromInline
    mutating func compactIncidentEdges(at vertex: Vertex, _ incident: OrderedSet<Edge>) -> Bool {
        // Keep the default vertex type concrete through the rebuild.
        if let hub = vertex as? OrderedVertexStorage.Vertex,
            let edges = incident as? OrderedSet<OrderedEdgeStorage<OrderedVertexStorage.Vertex>.Edge>
        {
            if let indexed = self as? IndexedEdgeStorage<OrderedEdgeStorage<OrderedVertexStorage.Vertex>> {
                return edit(indexed, leaving: .init(base: .init())) { $0.removeHub(at: hub, edges) }
            }
            if let ordered = self as? OrderedEdgeStorage<OrderedVertexStorage.Vertex> {
                return edit(ordered, leaving: .init()) { $0.removeEdges(at: hub) }
            }
        }
        guard let edges = incident as? OrderedSet<OrderedEdgeStorage<Vertex>.Edge> else { return false }
        if let indexed = self as? IndexedEdgeStorage<OrderedEdgeStorage<Vertex>> {
            return edit(indexed, leaving: .init(base: .init())) { $0.removeHub(at: vertex, edges) }
        }
        if let ordered = self as? OrderedEdgeStorage<Vertex> {
            return edit(ordered, leaving: .init()) { $0.removeEdges(at: vertex) }
        }
        return false
    }

    // `self` would share every buffer with its concrete copy and force the edit
    // to duplicate them. Leave an empty storage in its place until the edit ends.
    private mutating func edit<Storage>(_ storage: Storage, leaving empty: Storage, _ body: (inout Storage) -> Void) -> Bool {
        guard let empty = empty as? Self else { return false }
        self = empty
        var storage = storage
        body(&storage)
        if let edited = storage as? Self { self = edited }
        return true
    }
}

extension OrderedEdgeStorage {
    fileprivate mutating func removeEdges(at vertex: Vertex) {
        // Filling a table from arrays costs about half as much as `removeAll(where:)`.
        var keys: [Edge] = []
        var values: [(source: Vertex, destination: Vertex)] = []
        keys.reserveCapacity(_edges.count)
        values.reserveCapacity(_edges.count)
        for (edge, pair) in _edges where pair.source != vertex && pair.destination != vertex {
            keys.append(edge)
            values.append(pair)
        }
        _edges = OrderedDictionary(uncheckedUniqueKeys: keys, values: values)
    }

    // The table keeps its order by reindexing the shorter side of each removed
    // edge, so edges near either end are cheap to remove one at a time.
    @inlinable
    func prefersRebuilding(without edges: OrderedSet<Edge>) -> Bool {
        // Adding an edge to a new table costs about as much as reindexing two. Allocating the table costs about 16.
        let rebuild = 2 * (_edges.count - edges.count) + 16
        // Until an edge is removed, a descriptor's number is its position.
        let isContiguous = _edges.count == _nextId
        var separate = 0
        for (removed, edge) in edges.enumerated() {
            guard let index = isContiguous ? edge._id : _edges.index(forKey: edge) else { continue }
            let following = _edges.count - index
            // Earlier removals have brought the edge closer to an end, by one position each at most.
            let reindexed = Swift.max(0, Swift.min(index, following) - removed)
            // The edges that follow also move in memory, about 64 of them in the time that it takes to reindex one.
            separate += 1 + reindexed + following / 64
            if separate > rebuild { return true }
        }
        return false
    }
}

extension IndexedEdgeStorage {
    fileprivate mutating func removeHub<V: Hashable>(at vertex: V, _ incident: OrderedSet<Edge>) where Base == OrderedEdgeStorage<V> {
        // Filtering every row only pays off for a large hub with at least as many incident edges as survivors.
        let count = incident.count
        guard count >= 512, count >= _base.edgeCount - count else {
            for edge in incident {
                guard let (source, destination) = _base.endpoints(of: edge) else { continue }
                if source != vertex { rows[source, default: Row()].outgoing.remove(edge) }
                if destination != vertex { rows[destination, default: Row()].incoming.remove(edge) }
            }
            rows.removeValue(forKey: vertex)
            _base.removeEdges(at: vertex)
            return
        }

        _base.removeEdges(at: vertex)
        // Rebuild from the survivors if few edges remain or individual edits
        // have left more cached vertices than the original edges could touch.
        let remaining = _base.edgeCount
        guard remaining >= count / 2, rows.count / 2 <= count + remaining else {
            rebuildCaches()
            return
        }

        let live = _base._edges
        func keepingLiveEdges(_ edges: OrderedSet<Edge>) -> OrderedSet<Edge> {
            // Retain singleton rows without allocating a new set or a filter buffer.
            if edges.isEmpty { return [] }
            if edges.count == 1 { return live.index(forKey: edges[0]) == nil ? [] : edges }
            return edges.filter { live.index(forKey: $0) != nil }
        }
        rows = rows.compactMapValues { row in
            var kept = Row()
            kept.outgoing = keepingLiveEdges(row.outgoing)
            kept.incoming = keepingLiveEdges(row.incoming)
            return kept.outgoing.isEmpty && kept.incoming.isEmpty ? nil : kept
        }
    }
}
