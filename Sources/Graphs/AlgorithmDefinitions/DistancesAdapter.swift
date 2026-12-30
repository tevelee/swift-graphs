/// Adapts a strategy that produces predecessor trees to a caller-owned distance map.
/// Prefer a native distance strategy when available to avoid building the tree.
public struct DistanceProjection<Base: SingleSourceShortestPathAlgorithm>: ShortestDistancesAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Event = Base.Event
    public typealias Distance = Base.Weight
    @usableFromInline let base: Base

    @inlinable
    init(base: Base) { self.base = base }

    /// Copies finite distances. A negative cycle invalidates the result and leaves the supplied empty map unchanged.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map {
        var result = emptyMap
        shortestDistances(from: source, in: graph, storingIn: &result, observation: observation)
        return result
    }

    /// Work limits preserve settled labels. Task cancellation stops further writes,
    /// including when a caller-supplied map cancels the task from its setter.
    @discardableResult
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut else { return false }
        let paths = base.shortestPaths(from: source, in: graph, observation: observation)
        guard paths.status != .negativeCycle else { return false }
        for (vertex, cost) in paths.distances {
            guard !cancellation.hasRunOut else { return false }
            if case .finite(let value) = cost { distances[vertex] = value }
        }
        return paths.status == .complete && !cancellation.hasRunOut
    }
}

extension DistanceProjection: Sendable where Base: Sendable {}

extension DistanceProjection: StreamingRowStrategy where Base: StreamingRowStrategy {
    func sharingIncidences() -> Self {
        .init(base: base.sharingIncidences())
    }
}

extension DistanceProjection: RowListingStrategy where Base: RowListingStrategy {
    func sharingListing(_ vertices: [Base.RowVertex]) -> Self {
        .init(base: base.sharingListing(vertices))
    }
}

extension SingleSourceShortestPathAlgorithm {
    /// Uses an existing single-source strategy with `shortestDistances(from:storingIn:using:)`.
    /// When the strategy can read sources one at a time, `distanceRows(using:)`
    /// keeps that behavior through the projection.
    @inlinable
    public func distancesOnly() -> DistanceProjection<Self> { .init(base: self) }
}

extension ShortestDistancesAlgorithm where Self: SingleSourceShortestPathAlgorithm, Distance == Weight {
    /// Projects settled costs into caller-owned storage.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map {
        var result = emptyMap
        shortestDistances(from: source, in: graph, storingIn: &result, observation: observation)
        return result
    }

    /// Writes settled costs into the map. Returns `false` if the search stopped early.
    @discardableResult
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        distancesOnly().shortestDistances(from: source, in: graph, storingIn: &distances, observation: observation)
    }
}
