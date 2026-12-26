import OrderedCollections

extension EdgeStorage {
    @inlinable
    mutating func removeIncidentEdges<Properties: MutablePropertyMap>(of vertex: Vertex, properties: inout Properties)
    where Properties.Key == Edge, Properties.Value == EdgePropertyValues {
        // Preserve outgoing-then-incoming order and clear a loop's properties only once.
        let incident = UniqueElements(outgoingEdges(of: vertex)).orderedSet.union(incomingEdges(of: vertex))
        let compacted = incident.count > 3 && prefersCompacting(without: incident) && compactIncidentEdges(at: vertex, incident)
        for edge in incident {
            if !compacted { remove(edge: edge) }
            properties.removeValue(forKey: edge, defaultValue: .init())
        }
    }

    // Every removal from the ordered list moves the edges after it.
    // Move them once when that costs less than the separate removals.
    // Inlinable because most vertices have few edges: clients that know the
    // storage type decide without the casts, which cost as much as the removals.
    @inlinable
    func prefersCompacting(without incident: OrderedSet<Edge>) -> Bool {
        if let indexed = self as? IndexedEdgeStorage<OrderedEdgeStorage<Vertex>> { return indexed._base.prefersOnePass(removing: incident.count) }
        if let ordered = self as? OrderedEdgeStorage<Vertex> { return ordered.prefersOnePass(removing: incident.count) }
        return false
    }

    @usableFromInline
    mutating func compactIncidentEdges(at vertex: Vertex, _ incident: OrderedSet<Edge>) -> Bool {
        // Keep the default vertex type concrete through the rebuild.
        if let hub = vertex as? OrderedVertexStorage.Vertex,
            let edges = incident as? OrderedSet<OrderedEdgeStorage<OrderedVertexStorage.Vertex>.Edge>
        {
            if let indexed = self as? IndexedEdgeStorage<OrderedEdgeStorage<OrderedVertexStorage.Vertex>> {
                return edit(consume indexed, leaving: .init(base: .init())) { $0.removeHub(at: hub, edges) }
            }
            if let ordered = self as? OrderedEdgeStorage<OrderedVertexStorage.Vertex> {
                return edit(consume ordered, leaving: .init()) { $0.remove(edges: edges.elements) }
            }
        }
        guard let edges = incident as? OrderedSet<OrderedEdgeStorage<Vertex>.Edge> else { return false }
        if let indexed = self as? IndexedEdgeStorage<OrderedEdgeStorage<Vertex>> {
            return edit(consume indexed, leaving: .init(base: .init())) { $0.removeHub(at: vertex, edges) }
        }
        if let ordered = self as? OrderedEdgeStorage<Vertex> {
            return edit(consume ordered, leaving: .init()) { $0.remove(edges: edges.elements) }
        }
        return false
    }

    // `self` would share every buffer with its concrete copy and force the edit
    // to duplicate them. Leave an empty storage in its place until the edit ends.
    // The caller gives up its copy for the same reason.
    private mutating func edit<Storage>(_ storage: consuming Storage, leaving empty: Storage, _ body: (inout Storage) -> Void) -> Bool {
        guard let empty = empty as? Self else { return false }
        self = empty
        body(&storage)
        if let edited = storage as? Self { self = edited }
        return true
    }
}

extension OrderedEdgeStorage {
    // Moving short lists costs less than preparing a single pass.
    @inlinable
    func prefersOnePass(removing count: Int) -> Bool { count > 0 && edgeCount > (1 << 14) / count }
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
            _base.remove(edges: incident.elements)
            return
        }

        _base.remove(edges: incident.elements)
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
            if edges.count == 1 { return live.serialPosition(of: edges[0]) == nil ? [] : edges }
            return edges.filter { live.serialPosition(of: $0) != nil }
        }
        rows = rows.compactMapValues { row in
            var kept = Row()
            kept.outgoing = keepingLiveEdges(row.outgoing)
            kept.incoming = keepingLiveEdges(row.incoming)
            return kept.outgoing.isEmpty && kept.incoming.isEmpty ? nil : kept
        }
    }
}
