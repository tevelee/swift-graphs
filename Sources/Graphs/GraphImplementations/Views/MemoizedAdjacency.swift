// A cache can add adjacency to a graph that only supplies incidences.
// Forwarding views preserve that distinction, including through nested caches.
@usableFromInline
protocol CachedAdjacency: AdjacencyGraph {
    static var derivesNeighbors: Bool { get }
    func canReuseNeighbors(of vertex: VertexDescriptor, checked: Bool) -> Bool
}

@usableFromInline
protocol ForwardingAdjacency: CachedAdjacency {
    associatedtype Base: CachedAdjacency where Base.VertexDescriptor == VertexDescriptor
    var base: Base { get }
}

extension ForwardingAdjacency {
    @inlinable static var derivesNeighbors: Bool { Base.derivesNeighbors }
    @inlinable func canReuseNeighbors(of vertex: VertexDescriptor, checked: Bool) -> Bool {
        base.canReuseNeighbors(of: vertex, checked: checked)
    }
}

extension ComputedVertexPropertyGraph: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {}
extension ComputedEdgePropertyGraph: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {}
extension CancellableGraphView: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {}
extension IncomingEdgeIndex: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {}
extension BipartiteGraphView: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {}
extension DAGView: ForwardingAdjacency, CachedAdjacency where Base: CachedAdjacency {}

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
