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

    @inlinable
    init(values: [Vertex: Cost<Distance>], isComplete: Bool) {
        self.isComplete = isComplete
        self.values = isComplete ? values : [:]
    }
}
extension Eccentricities: Sendable where Vertex: Sendable, Distance: Sendable {}
