@usableFromInline
typealias EulerianEndpoints<Vertex> = (start: Vertex, end: Vertex, incidentVertexCount: Int, edgeCount: Int)

/// Retain the original outgoing rows only when degree queries could consume them.
/// Isolated vertices only supply the start of a zero-edge trail.
@usableFromInline
struct EulerianPass<Base: BidirectionalGraph & VertexListGraph>: IncidenceGraph where Base.VertexDescriptor: Hashable {
    @usableFromInline typealias VertexDescriptor = Base.VertexDescriptor
    @usableFromInline typealias EdgeDescriptor = Base.EdgeDescriptor
    @usableFromInline let base: Base
    @usableFromInline var listing: [VertexDescriptor] = []
    @usableFromInline let cancellation = GraphCancellation(Base.self)
    @usableFromInline let endpoints: EulerianEndpoints<VertexDescriptor>
    @usableFromInline var rows: [VertexDescriptor: [EdgeDescriptor]] = [:]

    @inlinable
    init?(_ graph: Base, closed: Bool, retainingRows: Bool = true, recordingVertices: Bool = false) {
        guard !cancellation.hasRunOut else { return nil }
        base = graph
        let undirected = graph.isUndirected
        let retain = retainingRows && !(Base.self is any StoredIncidences.Type)
        var first: VertexDescriptor?
        var firstIncident: VertexDescriptor?
        var start: VertexDescriptor?
        var end: VertexDescriptor?
        var incidentVertices = 0
        var outgoingIncidences = 0

        // Count each incident vertex once without reading past a degree mismatch.
        let unique = Base.Vertices.self == UniqueElements<VertexDescriptor>.self
        var seen: Set<VertexDescriptor> = []
        for vertex in cancellation.elements(graph.vertices()) {
            guard unique || seen.insert(vertex).inserted else { continue }
            guard !cancellation.hasRunOut else { return nil }
            if recordingVertices { listing.append(vertex) }
            if first == nil { first = vertex }
            let outgoing: Int
            if retain {
                let row = cancellation.collected(graph.outgoingEdges(of: vertex))
                if !row.isEmpty { rows[vertex] = row }
                outgoing = row.count
            } else {
                outgoing = graph.outDegree(of: vertex)
            }
            guard !cancellation.hasRunOut else { return nil }
            let incoming = undirected ? outgoing : graph.inDegree(of: vertex)
            guard outgoing > 0 || incoming > 0 else { continue }
            if firstIncident == nil { firstIncident = vertex }
            incidentVertices += 1
            outgoingIncidences += outgoing

            if undirected {
                guard !outgoing.isMultiple(of: 2) else { continue }
                guard !closed, end == nil else { return nil }
                if start == nil { start = vertex } else { end = vertex }
            } else {
                switch outgoing - incoming {
                    case 0: continue
                    case 1 where !closed && start == nil: start = vertex
                    case -1 where !closed && end == nil: end = vertex
                    default: return nil
                }
            }
        }

        guard !cancellation.hasRunOut, (start == nil) == (end == nil), let origin = start ?? firstIncident ?? first else { return nil }
        endpoints = (
            start: origin,
            end: end ?? origin,
            incidentVertexCount: incidentVertices,
            edgeCount: undirected ? outgoingIncidences / 2 : outgoingIncidences
        )
    }

    @usableFromInline func outgoingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
        cancellation.elements(rows[vertex] ?? [])
    }
    @usableFromInline func outDegree(of vertex: VertexDescriptor) -> Int { rows[vertex]?.count ?? 0 }
    @usableFromInline func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    @usableFromInline func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { cancellation.hasRunOut ? nil : base.destination(of: edge) }
}

extension EulerianPass: TaskCancellableGraph where Base: TaskCancellableGraph {
    @usableFromInline static var checksTaskCancellation: Bool { GraphCancellation(Base.self).enabled }
}

extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    @inlinable
    func hasEulerianTrail(closed: Bool) -> Bool {
        guard let pass = EulerianPass(self, closed: closed) else { return false }
        let endpoints = pass.endpoints
        if Self.self is any StoredIncidences.Type {
            return reachesIncidentVertices(from: endpoints.start, count: endpoints.incidentVertexCount)
        }
        let connected = pass.reachesIncidentVertices(from: endpoints.start, count: endpoints.incidentVertexCount)
        return connected && !hasRunOut
    }
}

extension EulerianQueries {
    /// Whether a trail can use every edge exactly once. Isolated vertices may be skipped.
    @inlinable
    public func hasPath() -> Bool {
        graph.hasEulerianTrail(closed: false)
    }

    /// Whether a closed trail can use every edge exactly once. A nonempty edgeless graph has a trivial cycle.
    @inlinable
    public func hasCycle() -> Bool {
        graph.hasEulerianTrail(closed: true)
    }

    /// Checks trail eligibility with the supplied connectivity algorithm, rooted at the admissible start.
    /// Custom strategies run on the original graph and must support repeatable reads.
    @inlinable
    public func hasPath(using connectivityAlgorithm: some ConnectedPropertyAlgorithm<Base>) -> Bool {
        graph.hasEulerianTrail(closed: false, using: connectivityAlgorithm)
    }

    /// Checks closed-trail eligibility among the vertices incident to an edge.
    /// Custom strategies run on the original graph and must support repeatable reads.
    @inlinable
    public func hasCycle(using connectivityAlgorithm: some ConnectedPropertyAlgorithm<Base>) -> Bool {
        graph.hasEulerianTrail(closed: true, using: connectivityAlgorithm)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    // With admissible Eulerian degrees, weak connectivity is equivalent to reaching
    // every non-isolated vertex by following edges from the selected start.
    @inlinable
    func reachesIncidentVertices(from start: VertexDescriptor, count: Int) -> Bool {
        guard count > 1 else { return true }
        var reached: Set<VertexDescriptor> = [start]
        expandReachability(from: [start], into: &reached, untilCount: count)
        return reached.count == count
    }
}
