import OrderedCollections

extension OrbitAlgorithm {
    /// Records each vertex's first visit using a hash table.
    @inlinable
    public static func firstVisit<Vertex>() -> Self where Self == FirstVisitOrbit<Vertex> {
        .init()
    }
}

/// Finds the cycle entry from the recorded index of the first repeated vertex.
/// Calls the successor once per distinct vertex and uses O(n) storage for n distinct vertices.
public struct FirstVisitOrbit<Vertex: Hashable>: OrbitAlgorithm, Sendable {
    public typealias Event = OrbitEvent<Vertex>

    /// Creates a hash-based first-visit strategy.
    @inlinable public init() {}

    @inlinable
    public func orbit(
        from start: Vertex,
        successor: (Vertex) throws -> Vertex,
        observation: AlgorithmObservation<Event>?
    ) rethrows -> Orbit<Vertex> {
        var visited = OrderedSet<Vertex>()
        var vertex = start
        var visit = visited.append(vertex)
        while visit.inserted {
            observation?.receive(.vertexDiscovered(vertex))
            vertex = try successor(vertex)
            visit = visited.append(vertex)
        }
        let orbit = Orbit(vertices: visited.elements, cycleStart: visit.index)
        observation?.receive(.cycleDetected(start: orbit.cycleStart, period: orbit.period))
        return orbit
    }
}
