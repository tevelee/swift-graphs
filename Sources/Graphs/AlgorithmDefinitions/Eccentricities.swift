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

extension AllPairsShortestPaths {
    /// Finds each source's greatest outgoing distance using only the saved costs.
    /// Read the radius, diameter, center and periphery from the same result.
    ///
    /// An unreachable destination gives its source infinite eccentricity. An
    /// incomplete search or a negative cycle yields an incomplete result with no
    /// values. A manually constructed table must have exactly the same destination
    /// keys as source keys in every row, including explicit `.infinite` entries.
    /// Otherwise the result is incomplete.
    ///
    /// - Complexity: O(V²) expected time and O(V) additional space.
    @inlinable
    public func eccentricities() -> Eccentricities<Vertex, Weight> {
        eccentricities(cancellation: GraphCancellation(enabled: false))
    }

    @inlinable
    func eccentricities(cancellation: GraphCancellation) -> Eccentricities<Vertex, Weight> {
        let incomplete = Eccentricities<Vertex, Weight>(values: [:], isComplete: false)
        guard status == .complete, !cancellation.hasRunOut else { return incomplete }
        var values = [Vertex: Cost<Weight>](minimumCapacity: distances.count)
        for (source, row) in distances {
            guard row.count == distances.count,
                row.keys.allSatisfy({ !cancellation.hasRunOut && distances[$0] != nil })
            else { return incomplete }
            let maximum = cancellation.enabled ? cancellation.elements(row.values).max() : row.values.max()
            guard let maximum, !cancellation.hasRunOut else { return incomplete }
            values[source] = maximum
            guard !cancellation.hasRunOut else { return incomplete }
        }
        return .init(values: values, isComplete: true)
    }
}
