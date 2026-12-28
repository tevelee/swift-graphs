// A cache can add adjacency to a graph that only supplies incidences.
// Forwarding views preserve that distinction, including through nested caches.
@usableFromInline
protocol CachedAdjacency: AdjacencyGraph {
    static var derivesNeighbors: Bool { get }
    func retainedNeighbors(of vertex: VertexDescriptor, matching edges: [EdgeDescriptor], checked: Bool) -> [VertexDescriptor]?
}

@usableFromInline
protocol ForwardingAdjacency: CachedAdjacency {
    associatedtype AdjacencyBase: CachedAdjacency where AdjacencyBase.VertexDescriptor == VertexDescriptor, AdjacencyBase.EdgeDescriptor == EdgeDescriptor
    var base: AdjacencyBase { get }
}

extension ForwardingAdjacency {
    @inlinable static var derivesNeighbors: Bool { AdjacencyBase.derivesNeighbors }
    @inlinable func retainedNeighbors(of vertex: VertexDescriptor, matching edges: [EdgeDescriptor], checked: Bool) -> [VertexDescriptor]? {
        base.retainedNeighbors(of: vertex, matching: edges, checked: checked)
    }
}

// These views define adjacency by projecting the outgoing incidences.
// A memoized read must resume the same row, even when the previous
// attempt was interrupted before producing its first neighbor.
@usableFromInline
protocol ProjectedAdjacency: CachedAdjacency {}

extension ProjectedAdjacency {
    @inlinable static var derivesNeighbors: Bool { true }
    @inlinable func retainedNeighbors(of vertex: VertexDescriptor, matching edges: [EdgeDescriptor], checked: Bool) -> [VertexDescriptor]? { nil }
}

extension FilteredGraphView: ProjectedAdjacency {}
extension OrderedIncidences: ProjectedAdjacency {}
extension ReversedGraphView: ProjectedAdjacency, CachedAdjacency where Base: BidirectionalGraph {}

// Swift 5.9 and 5.10 can reuse a less visible inferred Base witness
// from another conformance. Give the inlinable code its own witness.
extension ComputedVertexPropertyGraph: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {
    @usableFromInline typealias AdjacencyBase = Base
}
extension ComputedEdgePropertyGraph: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {
    @usableFromInline typealias AdjacencyBase = Base
}
extension CancellableGraphView: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {
    @usableFromInline typealias AdjacencyBase = Base
}
extension IncomingEdgeIndex: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {
    @usableFromInline typealias AdjacencyBase = Base
}
extension BipartiteGraphView: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {
    @usableFromInline typealias AdjacencyBase = Base
}
extension DAGView: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {
    @usableFromInline typealias AdjacencyBase = Base
}

extension MemoizedGraph: CachedAdjacency {
    @inlinable static var derivesNeighbors: Bool {
        (Base.self as? any CachedAdjacency.Type)?.derivesNeighbors ?? !(Base.self is any AdjacencyGraph.Type)
    }

    @inlinable func retainedNeighbors(of vertex: VertexDescriptor, matching edges: [EdgeDescriptor], checked: Bool) -> [VertexDescriptor]? {
        guard cache.retains(edges, at: vertex) else { return nil }
        // An unchecked inner cache may return a completed projection but
        // must not start resolving endpoints on behalf of a checked caller.
        if let hit = cache.neighbors(of: vertex) { return hit }
        guard !checked || cache.cancellation.enabled else { return nil }
        // Looking up a destination can itself read another cached vertex.
        cache.refresh(vertex)
        return resolveNeighbors(in: edges, of: vertex, revision: cache.revision)
    }
}

extension MemoizedGraph.Cache {
    // Vertex identity alone cannot distinguish two reads of the same row.
    // Share a projection only when both arrays still use the same storage.
    // A copy can always resolve its own endpoints, even for non-Equatable edges.
    @inlinable
    func retains(_ edges: [Base.EdgeDescriptor], at vertex: Base.VertexDescriptor) -> Bool {
        // Hashing can also evict and reload the row without clearing
        // the cache. Validate the snapshot before sharing its projection.
        let version = rowVersion
        let rows = outgoing
        guard let current = rows[vertex]?.edges, version == rowVersion, current.count == edges.count else { return false }
        return current.withUnsafeBufferPointer { stored in
            edges.withUnsafeBufferPointer { $0.baseAddress == stored.baseAddress }
        }
    }
}

// A cancellation view wraps a completed row in a sequence. Preserve the
// underlying array so nested caches can still share resolved destinations.
// The caller checks cancellation both before and after the read.
protocol CheckedIncidenceRow {
    var underlyingRow: Any? { get }
}

extension CancellableGraphView.Elements: CheckedIncidenceRow {
    var underlyingRow: Any? {
        if let nested = retainedSource as? any CheckedIncidenceRow { return nested.underlyingRow }
        return retainedSource
    }
}

extension MemoizedGraph {
    @usableFromInline
    func checkedOutgoingRow(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        let edges = base.outgoingEdges(of: vertex)
        if let checked = edges as? any CheckedIncidenceRow, let row = checked.underlyingRow as? [EdgeDescriptor] { return row }
        return Array(edges)
    }
}

extension MemoizedGraph {
    @inlinable
    func projectedNeighbors(in row: [EdgeDescriptor]) -> [VertexDescriptor] {
        var vertices: [VertexDescriptor] = []
        vertices.reserveCapacity(row.count)
        rowCancellation.forEach(row) { edge in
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
                return graph.retainedNeighbors(of: query, matching: edges, checked: rowCancellation.enabled) as? [VertexDescriptor]
            }
            vertices = retained(inner) ?? projectedNeighbors(in: row)
        } else {
            vertices = projectedNeighbors(in: row)
        }
        return saveNeighbors(vertices, of: vertex, revision: revision, derivedFrom: row)
    }
}

extension MemoizedGraph {
    @inlinable
    func loadNeighbors(of vertex: VertexDescriptor, revision: UInt) -> [VertexDescriptor] {
        // Open the base's optional conformance on runtimes predating constrained existential casts.
        func neighbors<G: AdjacencyGraph>(_ graph: G) -> [VertexDescriptor]? {
            guard let query = vertex as? G.VertexDescriptor else { return nil }
            if rowCancellation.enabled || !cache.unfinished.isEmpty {
                return cache.collect(
                    at: vertex,
                    revision: revision,
                    policy: rowCancellation,
                    in: \.adjacent,
                    reading: graph.adjacentVertices(of: query),
                    convert: { $0 as? [VertexDescriptor] ?? [] }
                )
            }
            return Array(graph.adjacentVertices(of: query)) as? [VertexDescriptor]
        }
        if !cache.projectsAdjacency, let graph = readingBase as? any AdjacencyGraph, let neighbors = neighbors(graph) {
            return saveNeighbors(neighbors, of: vertex, revision: revision)
        }
        // Retain the edges before borrowing a projection. Each cache
        // can evict this vertex independently.
        let row = graphForMiss(since: revision).outgoingEdges(of: vertex)
        guard !rowCancellation.hasRunOut else { return [] }
        return resolveNeighbors(in: row, of: vertex, revision: revision)
    }

    @inlinable
    func saveNeighbors(
        _ vertices: [VertexDescriptor],
        of vertex: VertexDescriptor,
        revision: UInt,
        derivedFrom row: [EdgeDescriptor]? = nil
    ) -> [VertexDescriptor] {
        guard !rowCancellation.hasRunOut else { return [] }
        if revision == cache.revision && cache.capacity != 0 {
            // An endpoint callback can evict and reload the vertex while we resolve the row.
            if let row, cache.capacity != nil, !cache.retains(row, at: vertex) { return vertices }
            cache.touch(vertex)
            cache.store(vertices, at: vertex, in: \.adjacent, revision: revision)
        }
        return vertices
    }
}
