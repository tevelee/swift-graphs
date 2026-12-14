/// Adapts a strategy that produces predecessor trees to a caller-owned distance map.
/// Prefer a native distance strategy when available to avoid building the tree.
public struct DistanceProjection<Base: SingleSourceShortestPathAlgorithm>: ShortestDistancesAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Event = Base.Event
    public typealias Distance = Base.Weight
    fileprivate let base: Base

    /// Copies finite distances. A negative cycle invalidates the result and leaves the supplied empty map unchanged.
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map {
        let paths = base.shortestPaths(from: source, in: graph, observation: observation)
        guard !paths.hasNegativeCycle, !graph.hasRunOut else { return emptyMap }
        var result = emptyMap
        for (vertex, cost) in paths.distances {
            if case .finite(let value) = cost { result[vertex] = value }
        }
        return result
    }
}
extension SingleSourceShortestPathAlgorithm {
    /// Uses an existing single-source strategy with `shortestDistances(from:storingIn:using:)`.
    public func distancesOnly() -> DistanceProjection<Self> { .init(base: self) }
}

extension ShortestDistancesAlgorithm where Self: SingleSourceShortestPathAlgorithm, Distance == Weight {
    /// Projects the finite costs of a completed search into caller-owned storage.
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map {
        distancesOnly().shortestDistances(from: source, in: graph, storingIn: emptyMap, observation: observation)
    }
}
