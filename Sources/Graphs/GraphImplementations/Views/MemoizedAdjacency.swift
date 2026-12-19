// A cache can add adjacency to a graph that only supplies incidences.
// Forwarding views preserve that distinction, including through nested caches.
@usableFromInline
protocol CachedAdjacency: AdjacencyGraph {
    static var derivesNeighbors: Bool { get }
    func retainedNeighbors(of vertex: VertexDescriptor, checked: Bool) -> [VertexDescriptor]?
}

@usableFromInline
protocol ForwardingAdjacency: CachedAdjacency {
    associatedtype AdjacencyBase: CachedAdjacency where AdjacencyBase.VertexDescriptor == VertexDescriptor
    var base: AdjacencyBase { get }
}

extension ForwardingAdjacency {
    @inlinable static var derivesNeighbors: Bool { AdjacencyBase.derivesNeighbors }
    @inlinable func retainedNeighbors(of vertex: VertexDescriptor, checked: Bool) -> [VertexDescriptor]? {
        base.retainedNeighbors(of: vertex, checked: checked)
    }
}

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

    @inlinable func retainedNeighbors(of vertex: VertexDescriptor, checked: Bool) -> [VertexDescriptor]? {
        // An unchecked inner cache may return a completed projection but
        // must not start resolving endpoints on behalf of a checked caller.
        if let hit = cache.neighbors(of: vertex) { return hit }
        guard !checked || cache.cancellation.enabled, let row = cache.outgoing[vertex] else { return nil }
        // Looking up a destination can itself read another cached vertex.
        cache.refresh(vertex)
        return resolveNeighbors(in: row.edges, of: vertex, revision: cache.revision)
    }
}
