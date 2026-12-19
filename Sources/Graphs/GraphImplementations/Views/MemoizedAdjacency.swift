// A cache can add adjacency to a graph that only supplies incidences.
// Forwarding views preserve that distinction, including through nested caches.
@usableFromInline
protocol CachedAdjacency: AdjacencyGraph {
    static var derivesNeighbors: Bool { get }
    func canReuseNeighbors(of vertex: VertexDescriptor, checked: Bool) -> Bool
}

@usableFromInline
protocol ForwardingAdjacency: CachedAdjacency {
    associatedtype AdjacencyBase: CachedAdjacency where AdjacencyBase.VertexDescriptor == VertexDescriptor
    var base: AdjacencyBase { get }
}

extension ForwardingAdjacency {
    @inlinable static var derivesNeighbors: Bool { AdjacencyBase.derivesNeighbors }
    @inlinable func canReuseNeighbors(of vertex: VertexDescriptor, checked: Bool) -> Bool {
        base.canReuseNeighbors(of: vertex, checked: checked)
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

    @inlinable func canReuseNeighbors(of vertex: VertexDescriptor, checked: Bool) -> Bool {
        // An unchecked inner cache may return a completed projection but
        // must not start resolving endpoints on behalf of a checked caller.
        cache.adjacent[vertex] != nil || ((!checked || cache.cancellation.enabled) && cache.outgoing[vertex] != nil)
    }
}

extension MemoizedGraph {
    @inlinable var projectsAdjacency: Bool {
        (Base.self as? any CachedAdjacency.Type)?.derivesNeighbors == true
    }

    @inlinable func innerRetainsNeighbors(of vertex: VertexDescriptor) -> Bool {
        func retained<G: CachedAdjacency>(_ inner: G) -> Bool {
            guard let key = vertex as? G.VertexDescriptor else { return false }
            return inner.canReuseNeighbors(of: key, checked: cache.cancellation.enabled)
        }
        guard let inner = base as? any CachedAdjacency else { return false }
        return retained(inner)
    }
}
