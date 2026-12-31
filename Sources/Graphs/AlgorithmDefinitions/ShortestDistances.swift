/// Computes the minimum cost from one source to each reachable vertex.
/// The caller supplies the vertex property map, so a strategy can use dense or sparse storage.
public protocol ShortestDistancesAlgorithm<Graph, Distance>: AlgorithmObserving {
    /// The graph on which the strategy runs.
    associatedtype Graph: IncidenceGraph
    /// The cost of reaching a vertex.
    associatedtype Distance

    /// Writes minimum costs into the caller's map, which must initially read nil for every vertex.
    /// Returns true if the row is complete and valid for analysis. Strategies with work limits
    /// must implement this overload and return false if the search stopped early.
    @discardableResult
    func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
}

extension ShortestDistancesAlgorithm {
    /// Computes distances in the supplied map without attaching an observation.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map
    ) -> Map {
        shortestDistances(from: source, in: graph, storingIn: emptyMap, observation: nil)
    }

    /// Returns the supplied map with settled distances. Pass the map by reference to also read completion.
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

    /// Writes minimum costs into a map initially containing nil at every vertex.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    @discardableResult
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map
    ) -> Bool {
        shortestDistances(from: source, in: graph, storingIn: &distances, observation: nil)
    }
}

extension IncidenceGraph {
    /// Computes minimum costs in a caller-supplied map initially containing nil at every vertex.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistances<Distance, Map: MutablePropertyMap<VertexDescriptor, Distance?>>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map,
        using algorithm: some ShortestDistancesAlgorithm<Self, Distance>
    ) -> Map {
        algorithm.shortestDistances(from: source, in: self, storingIn: emptyMap, observation: nil)
    }

    /// Writes minimum costs into the supplied map. Initially every vertex must map to nil.
    /// Returns true for a complete row. If the search stops early, settled labels remain
    /// available and missing entries can still be reachable.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    @discardableResult
    public func shortestDistances<Distance, Map: MutablePropertyMap<VertexDescriptor, Distance?>>(
        from source: VertexDescriptor,
        storingIn distances: inout Map,
        using algorithm: some ShortestDistancesAlgorithm<Self, Distance>
    ) -> Bool {
        algorithm.shortestDistances(from: source, in: self, storingIn: &distances, observation: nil)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum cost from the source to each vertex reached by the strategy.
    /// To distinguish a partial row from a complete one, pass an initially empty map by reference.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistances<Distance>(
        from source: VertexDescriptor,
        using algorithm: some ShortestDistancesAlgorithm<Self, Distance>
    ) -> [VertexDescriptor: Distance] {
        shortestDistances(from: source, storingIn: SparsePropertyMap<VertexDescriptor, Distance>(), using: algorithm).values
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Returns the minimum cost from the source to each reachable vertex using Dijkstra.
        ///
        /// Mark weights of a signed type with ``CostDefinition/nonnegative(_:)``. For negative weights, pass a strategy such as
        /// `.bellmanFord(weight:)` to `shortestDistances(from:using:)`.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestDistances<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] {
            shortestDistances(from: source, using: .dijkstra(weight: weight))
        }
    #endif
}

extension ObservedAlgorithm: ShortestDistancesAlgorithm where Base: ShortestDistancesAlgorithm {
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(ShortestDistancesAlgorithm, Distance)
        public typealias RowDistance = Base.Distance
    #endif
    public typealias Graph = Base.Graph
    public typealias Distance = Base.Distance

    /// Returns the supplied map with distances from the wrapped strategy, forwarding events to both observers.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Base.Graph.VertexDescriptor, Base.Distance?>>(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Map {
        withObservation(observation) { base, combined in base.shortestDistances(from: source, in: graph, storingIn: emptyMap, observation: combined) }
    }

    @inlinable
    @discardableResult
    public func shortestDistances<Map: MutablePropertyMap<Base.Graph.VertexDescriptor, Base.Distance?>>(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Bool {
        withObservation(observation) { base, combined in
            base.shortestDistances(from: source, in: graph, storingIn: &distances, observation: combined)
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    extension MultiSourceQueries where Base.VertexDescriptor: Hashable {
        /// Returns the minimum cost from the nearest source to each reachable vertex using Dijkstra.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestDistances<W: NonnegativeWeight>(
            weight: CostDefinition<Base, W>
        ) -> [Base.VertexDescriptor: W.Distance] {
            shortestDistances(using: .dijkstra(weight: weight))
        }
    }
#endif
