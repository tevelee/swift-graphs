/// The walk from a starting vertex in a deterministic graph, up to its first repeat.
///
/// Each vertex must have one stable successor, and the walk must eventually repeat.
/// Step zero is the starting vertex. Steps beyond the first lap reuse the stored cycle.
public struct Orbit<Vertex: Hashable> {
    /// Distinct vertices in visit order, including the initial path and one full lap.
    public let vertices: [Vertex]

    /// The step at which the walk first enters the cycle.
    public let cycleStart: Int

    /// The number of steps in one lap.
    @inlinable public var period: Int { vertices.count - cycleStart }

    /// Calls `successor` once per distinct vertex. For constant-time hashing and successor
    /// lookup, expected construction time and storage are linear in the number of vertices visited.
    @inlinable
    public init(from start: Vertex, successor: (Vertex) throws -> Vertex) rethrows {
        var firstVisit: [Vertex: Int] = [:]
        var vertices: [Vertex] = []
        var vertex = start
        while true {
            if let step = firstVisit.updateValue(vertices.count, forKey: vertex) {
                self.vertices = vertices
                cycleStart = step
                return
            }
            vertices.append(vertex)
            vertex = try successor(vertex)
        }
    }

    /// Returns the vertex after a nonnegative number of steps in O(1) time.
    @inlinable
    public subscript(step: Int) -> Vertex {
        precondition(step >= 0, "An orbit starts at step zero")
        if step < vertices.count { return vertices[step] }
        return vertices[cycleStart + (step - cycleStart) % period]
    }
}

extension Orbit: Sendable where Vertex: Sendable {}
