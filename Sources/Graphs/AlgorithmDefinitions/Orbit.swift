/// The walk from a starting vertex in a deterministic graph, up to its first repeat.
///
/// Each vertex must have one stable successor, and the walk must eventually repeat.
/// Step zero is the starting vertex. Steps beyond the first lap reuse the stored cycle.
public struct Orbit<Vertex> {
    /// Distinct vertices in visit order, including the initial path and one full lap.
    public let vertices: [Vertex]

    /// The step at which the walk first enters the cycle.
    public let cycleStart: Int

    /// The number of steps in one lap.
    @inlinable public var period: Int { vertices.count - cycleStart }

    /// Creates an orbit from the initial path and one full lap, in visit order.
    /// The cycle starts at a valid index in `vertices` and follows its last element back to that index.
    @inlinable
    public init(vertices: [Vertex], cycleStart: Int) {
        precondition(vertices.indices.contains(cycleStart), "The cycle must start at a recorded vertex")
        self.vertices = vertices
        self.cycleStart = cycleStart
    }

    /// Traces a walk with the supplied strategy. Each step must have a stable successor.
    @inlinable
    public init(
        from start: Vertex,
        using algorithm: some OrbitAlgorithm<Vertex>,
        successor: (Vertex) throws -> Vertex
    ) rethrows {
        self = try algorithm.orbit(from: start, successor: successor)
    }

    /// Returns the vertex after a nonnegative number of steps in O(1) time.
    @inlinable
    public subscript(step: Int) -> Vertex {
        precondition(step >= 0, "An orbit starts at step zero")
        if step < vertices.count { return vertices[step] }
        return vertices[cycleStart + (step - cycleStart) % period]
    }
}

extension Orbit where Vertex: Hashable {
    /// Calls `successor` once per distinct vertex using the first-visit strategy.
    /// With constant-time hashing and successor lookup, expected construction time and storage are linear.
    @inlinable
    public init(from start: Vertex, successor: (Vertex) throws -> Vertex) rethrows {
        try self.init(from: start, using: .firstVisit(), successor: successor)
    }
}

extension Orbit: Sendable where Vertex: Sendable {}

/// Traces a deterministic walk through its initial path and one complete cycle.
public protocol OrbitAlgorithm<Vertex>: AlgorithmObserving {
    /// The state advanced by the successor function.
    associatedtype Vertex

    /// Returns an indexed orbit for a stable successor function that eventually repeats.
    /// A strategy may evaluate the successor of a vertex more than once.
    func orbit(
        from start: Vertex,
        successor: (Vertex) throws -> Vertex,
        observation: AlgorithmObservation<Event>?
    ) rethrows -> Orbit<Vertex>
}

extension OrbitAlgorithm {
    /// Traces the orbit from the starting vertex.
    @inlinable
    public func orbit(from start: Vertex, successor: (Vertex) throws -> Vertex) rethrows -> Orbit<Vertex> {
        try orbit(from: start, successor: successor, observation: nil)
    }
}

extension ObservedAlgorithm: OrbitAlgorithm where Base: OrbitAlgorithm {
    public typealias Vertex = Base.Vertex

    @inlinable
    public func orbit(
        from start: Base.Vertex,
        successor: (Base.Vertex) throws -> Base.Vertex,
        observation: AlgorithmObservation<Base.Event>?
    ) rethrows -> Orbit<Base.Vertex> {
        try withObservation(observation) { base, combined in try base.orbit(from: start, successor: successor, observation: combined) }
    }
}

/// Events emitted by the built-in orbit strategies.
#if hasAttribute(nonexhaustive)
    @nonexhaustive
#endif
public enum OrbitEvent<Vertex>: VertexDiscoveredEvent, HasEventCases {
    /// Selectors shared by the orbit strategies.
    public enum Cases {
        /// Selects distinct vertices in walk order.
        public static var vertexDiscovered: AlgorithmEventCase<OrbitEvent, Vertex> { .vertexDiscovered }

        /// Selects the start index and period of the first cycle.
        public static var cycleDetected: AlgorithmEventCase<OrbitEvent, (start: Int, period: Int)> {
            .init {
                guard case .cycleDetected(let start, let period) = $0 else { return nil }
                return (start, period)
            }
        }
    }

    /// A distinct vertex was recorded in the result, in walk order.
    case vertexDiscovered(Vertex)
    /// The walk closed after its initial path and one full lap.
    case cycleDetected(start: Int, period: Int)

    /// Returns the vertex recorded by a discovery event.
    @inlinable
    public static func discoveredVertex(from event: Self) -> Vertex? {
        guard case .vertexDiscovered(let vertex) = event else { return nil }
        return vertex
    }
}

extension OrbitEvent: Sendable where Vertex: Sendable {}
