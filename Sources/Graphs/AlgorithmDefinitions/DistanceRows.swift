/// Distances recorded by one source search, without predecessor storage.
public struct DistanceRow<Vertex: Hashable, Distance> {
    /// The vertex that started the search.
    public let source: Vertex
    /// Settled labels, including those available when a work budget stopped the search.
    public let distances: [Vertex: Distance]
    /// Whether the strategy finished with a valid row for analysis.
    /// A missing entry in an incomplete row can still be reachable. For a strategy that
    /// detects negative cycles, use `lazy.shortestPathsForAllPairs(repeating:)` and inspect each row’s
    /// `status` when you need to distinguish a negative cycle from an interruption.
    public let isComplete: Bool

    /// Records a source, its labels and the strategy’s completion report.
    @inlinable
    public init(source: Vertex, distances: [Vertex: Distance], isComplete: Bool) {
        self.source = source
        self.distances = distances
        self.isComplete = isComplete
    }
}

extension DistanceRow: PropertyMap {
    /// Reads the saved distance to a destination without advancing the row iterator.
    /// A missing label returns nil. Check `isComplete` before treating a listed
    /// vertex with no label as unreachable.
    /// - Complexity: Expected O(1).
    @inlinable
    public subscript(destination: Vertex) -> Distance? { distances[destination] }
}

extension DistanceRow where Distance: Comparable {
    /// Returns a matching vertex with the least recorded distance, or nil if no recorded vertex matches.
    /// Any tied vertex can win. On an incomplete row, an unrecorded vertex may be closer.
    /// - Complexity: O(n) for n recorded labels, with constant extra space.
    @inlinable
    public func closestVertex(where matches: (Vertex) -> Bool) -> Vertex? {
        distances.closestMatch(where: matches, distance: { $0 })?.vertex
    }

    /// Returns the least recorded distance to a matching vertex, or nil if no recorded vertex matches.
    /// On an incomplete row, an unrecorded vertex may be closer.
    /// - Complexity: O(n) for n recorded labels, with constant extra space.
    @inlinable
    public func shortestDistance(where matches: (Vertex) -> Bool) -> Distance? {
        distances.closestMatch(where: matches, distance: { $0 })?.distance
    }
}

extension DistanceRow: Sendable where Vertex: Sendable, Distance: Sendable {}
extension DistanceRow: Equatable where Distance: Equatable {}
