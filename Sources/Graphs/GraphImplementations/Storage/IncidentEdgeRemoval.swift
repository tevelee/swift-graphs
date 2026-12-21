import OrderedCollections

extension EdgeStorage {
    @inlinable
    mutating func removeIncidentEdges<Properties: MutablePropertyMap>(of vertex: Vertex, properties: inout Properties)
    where Properties.Key == Edge, Properties.Value == EdgePropertyValues {
        // Preserve outgoing-then-incoming order and clear a loop's properties only once.
        let incident = OrderedSet(outgoingEdges(of: vertex)).union(incomingEdges(of: vertex))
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
        if var indexed = self as? CacheInOutEdges<OrderedEdgeStorage<Vertex>> {
            guard count >= indexed.edgeCount - count else { return false }
            indexed.base.removeEdges(at: vertex)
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
