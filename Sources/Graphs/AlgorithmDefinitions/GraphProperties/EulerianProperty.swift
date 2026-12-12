@usableFromInline
typealias EulerianEndpoints<Vertex> = (start: Vertex, end: Vertex, incidentVertexCount: Int, edgeCount: Int)

extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    @usableFromInline
    var usesUndirectedEulerianDegrees: Bool { Self.self is any UndirectedIncidenceGraph.Type }

    /// Finds admissible endpoints from directed degree balance or undirected degree parity.
    /// Isolated vertices only supply the start of a zero-edge trail.
    @inlinable
    func eulerianEndpoints(closed: Bool) -> EulerianEndpoints<VertexDescriptor>? {
        let undirected = usesUndirectedEulerianDegrees
        var first: VertexDescriptor?
        var firstIncident: VertexDescriptor?
        var start: VertexDescriptor?
        var end: VertexDescriptor?
        var incidentVertices = 0
        var outgoingIncidences = 0

        for vertex in vertices() {
            if first == nil { first = vertex }
            let outgoing = outDegree(of: vertex)
            let incoming = undirected ? outgoing : inDegree(of: vertex)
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

        guard (start == nil) == (end == nil), let origin = start ?? firstIncident ?? first else { return nil }
        return (
            start: origin,
            end: end ?? origin,
            incidentVertexCount: incidentVertices,
            edgeCount: undirected ? outgoingIncidences / 2 : outgoingIncidences
        )
    }

    /// Whether a trail can use every edge exactly once. Isolated vertices may be skipped.
    @inlinable
    public func hasEulerianPath() -> Bool {
        guard let endpoints = eulerianEndpoints(closed: false) else { return false }
        return reachesIncidentVertices(from: endpoints.start, count: endpoints.incidentVertexCount)
    }

    /// Whether a closed trail can use every edge exactly once. A nonempty edgeless graph has a trivial cycle.
    @inlinable
    public func hasEulerianCycle() -> Bool {
        guard let endpoints = eulerianEndpoints(closed: true) else { return false }
        return reachesIncidentVertices(from: endpoints.start, count: endpoints.incidentVertexCount)
    }

    /// Checks trail eligibility with the supplied connectivity algorithm, rooted at the admissible start.
    @inlinable
    public func hasEulerianPath(using connectivityAlgorithm: some ConnectedPropertyAlgorithm<Self>) -> Bool {
        guard let endpoints = eulerianEndpoints(closed: false) else { return false }
        return connectivityAlgorithm.areIncidentVerticesConnected(
            in: self,
            from: endpoints.start,
            count: endpoints.incidentVertexCount,
            observation: nil
        )
    }

    /// Checks closed-trail eligibility among the vertices incident to an edge.
    @inlinable
    public func hasEulerianCycle(using connectivityAlgorithm: some ConnectedPropertyAlgorithm<Self>) -> Bool {
        guard let endpoints = eulerianEndpoints(closed: true) else { return false }
        return connectivityAlgorithm.areIncidentVerticesConnected(
            in: self,
            from: endpoints.start,
            count: endpoints.incidentVertexCount,
            observation: nil
        )
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    // With admissible Eulerian degrees, weak connectivity is equivalent to reaching
    // every non-isolated vertex by following edges from the selected start.
    @inlinable
    func reachesIncidentVertices(from start: VertexDescriptor, count: Int) -> Bool {
        guard count > 1 else { return true }
        var reached: Set<VertexDescriptor> = [start]
        var pending = [start]
        while let vertex = pending.popLast() {
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), reached.insert(next).inserted else { continue }
                if reached.count == count { return true }
                pending.append(next)
            }
        }
        return false
    }
}
