extension OrbitAlgorithm {
    /// Uses Floyd's cycle detection with vertex equality.
    @inlinable
    public static func floyd<Vertex: Equatable>() -> Self where Self == FloydOrbit<Vertex> {
        .init(by: ==)
    }

    /// Uses Floyd's cycle detection with the supplied equivalence relation.
    /// Equivalent vertices must have equivalent successors. Lookups return the first recorded representative.
    @inlinable
    public static func floyd<Vertex>(by areEquivalent: @escaping (Vertex, Vertex) -> Bool) -> Self where Self == FloydOrbit<Vertex> {
        .init(by: areEquivalent)
    }
}

/// Finds a cycle by advancing two cursors at different speeds, then records the initial path and one lap.
/// For n distinct vertices, this takes O(n) successor evaluations and comparisons, with O(1) storage beyond the returned vertices.
/// The successor may be evaluated several times at the same vertex.
public struct FloydOrbit<Vertex>: OrbitAlgorithm {
    public typealias Event = OrbitEvent<Vertex>

    @usableFromInline let areEquivalent: (Vertex, Vertex) -> Bool

    /// Replaces vertex equality. Equivalent vertices must have equivalent successors.
    @inlinable
    public func comparing(by areEquivalent: @escaping (Vertex, Vertex) -> Bool) -> Self { .init(by: areEquivalent) }

    /// Creates a strategy that recognizes repeated vertices using the supplied equivalence relation.
    @inlinable
    public init(by areEquivalent: @escaping (Vertex, Vertex) -> Bool) {
        self.areEquivalent = areEquivalent
    }

    @inlinable
    public func orbit(
        from start: Vertex,
        successor: (Vertex) throws -> Vertex,
        observation: AlgorithmObservation<Event>?
    ) rethrows -> Orbit<Vertex> {
        var slow = try successor(start)
        var fast = try successor(slow)
        while !areEquivalent(slow, fast) {
            slow = try successor(slow)
            fast = try successor(successor(fast))
        }

        // From the start and the meeting point, equal-speed cursors meet at the cycle entry.
        var vertex = start
        var vertices: [Vertex] = []
        while !areEquivalent(vertex, slow) {
            vertices.append(vertex)
            observation?.receive(.vertexDiscovered(vertex))
            vertex = try successor(vertex)
            slow = try successor(slow)
        }

        let entry = vertex
        let cycleStart = vertices.count
        repeat {
            vertices.append(vertex)
            observation?.receive(.vertexDiscovered(vertex))
            vertex = try successor(vertex)
        } while !areEquivalent(vertex, entry)

        let orbit = Orbit(vertices: vertices, cycleStart: cycleStart)
        observation?.receive(.cycleDetected(start: cycleStart, period: orbit.period))
        return orbit
    }
}
