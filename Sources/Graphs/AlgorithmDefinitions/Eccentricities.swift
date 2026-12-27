/// Maximum outgoing distances, with infinite cost for a source that cannot reach every vertex.
public struct Eccentricities<Vertex: Hashable, Distance: Comparable> {
    /// Whether every vertex has an eccentricity. An empty graph is complete.
    ///
    /// An unreachable destination gives its source an infinite eccentricity.
    /// If a search stops early, the result is incomplete and discards all values.
    public let isComplete: Bool

    /// A completed distance row contributes one eccentricity.
    public let values: [Vertex: Cost<Distance>]
    /// The smallest eccentricity, or nil for an empty graph or interrupted run.
    public var radius: Cost<Distance>? { values.values.min() }
    /// The largest eccentricity, or nil for an empty graph or interrupted run.
    public var diameter: Cost<Distance>? { values.values.max() }

    /// All vertices whose outgoing eccentricity equals the radius.
    /// Empty for an empty graph or interrupted run. If every eccentricity is infinite, every vertex ties.
    /// - Complexity: O(V) expected time, using only the saved values.
    public var center: Set<Vertex> { vertices(at: radius) }

    /// All vertices whose outgoing eccentricity equals the diameter.
    /// Empty for an empty graph or interrupted run. An infinite diameter selects every vertex
    /// that cannot reach at least one destination.
    /// - Complexity: O(V) expected time, using only the saved values.
    public var periphery: Set<Vertex> { vertices(at: diameter) }

    private func vertices(at cost: Cost<Distance>?) -> Set<Vertex> {
        guard let cost else { return [] }
        var result: Set<Vertex> = []
        for (vertex, value) in values where value == cost { result.insert(vertex) }
        return result
    }

    @inlinable
    init(values: [Vertex: Cost<Distance>], isComplete: Bool) {
        self.isComplete = isComplete
        self.values = isComplete ? values : [:]
    }
}

extension Eccentricities: PropertyMap {
    /// Reads a saved outgoing eccentricity. A vertex that cannot reach every
    /// destination has infinite cost. A missing vertex or an interrupted run returns nil.
    /// - Complexity: Expected O(1).
    @inlinable
    public subscript(vertex: Vertex) -> Cost<Distance>? { values[vertex] }
}

extension Eccentricities: Sendable where Vertex: Sendable, Distance: Sendable {}
