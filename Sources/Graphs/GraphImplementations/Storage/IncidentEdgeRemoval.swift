import OrderedCollections

extension EdgeStorage {
    @inlinable
    mutating func removeIncidentEdges<Properties: MutablePropertyMap>(of vertex: Vertex, properties: inout Properties)
    where Properties.Key == Edge, Properties.Value == EdgePropertyValues {
        // Preserve outgoing-then-incoming order and clear a loop's properties only once.
        let incident = UniqueElements(outgoingEdges(of: vertex)).storage.union(incomingEdges(of: vertex))
        // Below this size, rebuilding the index can cost more than shifting the rows.
        let compacted = incident.count >= 512 && compactIncidentEdges(at: vertex, count: incident.count)
        for edge in incident {
            if !compacted { remove(edge: edge) }
            properties.removeValue(forKey: edge, defaultValue: .init())
        }
    }

    // Repeated removals shift the ordered suffix on every edit. Rebuild only for
    // large hubs with at least as many incident edges as surviving edges.
    @usableFromInline
    mutating func compactIncidentEdges(at vertex: Vertex, count: Int) -> Bool {
        let survivors: Self?
        // Keep the default vertex type concrete through row filtering.
        if var indexed = self as? CacheInOutEdges<OrderedEdgeStorage<OrderedVertexStorage.Vertex>>,
            let hub = vertex as? OrderedVertexStorage.Vertex
        {
            guard count >= indexed.edgeCount - count else { return false }
            indexed.removeHub(at: hub, count: count)
            survivors = indexed as? Self
        } else if var indexed = self as? CacheInOutEdges<OrderedEdgeStorage<Vertex>> {
            guard count >= indexed.edgeCount - count else { return false }
            indexed.removeHub(at: vertex, count: count)
            survivors = indexed as? Self
        } else if var ordered = self as? OrderedEdgeStorage<Vertex> {
            guard count >= ordered.edgeCount - count else { return false }
            ordered.removeEdges(at: vertex)
            survivors = ordered as? Self
        } else {
            return false
        }
        guard let survivors else { return false }
        self = survivors
        return true
    }
}

extension OrderedEdgeStorage {
    fileprivate mutating func removeEdges(at vertex: Vertex) {
        _edges.removeAll { _, pair in pair.source == vertex || pair.destination == vertex }
    }
}

extension CacheInOutEdges {
    fileprivate mutating func removeHub<V: Hashable>(at vertex: V, count: Int) where Base == OrderedEdgeStorage<V> {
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
