/// Computes the minimum cost from one source to each reachable vertex.
/// The caller supplies the vertex property map, so a strategy can use dense or sparse storage.
public protocol ShortestDistancesAlgorithm<Graph, Distance>: AlgorithmObserving {
    /// The graph on which the strategy runs.
    associatedtype Graph: IncidenceGraph
    /// The cost of reaching a vertex.
    associatedtype Distance

    /// Records a zero distance for the source and a minimum cost for each reachable vertex.
    /// The supplied map must initially contain nil at every vertex.
    func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map

    /// Writes minimum costs into the caller's map, which must initially read nil for every vertex.
    /// The default assigns the result of the map-returning method to the supplied variable.
    func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    )
}

extension ShortestDistancesAlgorithm {
    /// Computes distances in the supplied map without attaching an observation.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map
    ) -> Map {
        shortestDistances(from: source, in: graph, storingIn: emptyMap, observation: nil)
    }

    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) {
        distances = shortestDistances(from: source, in: graph, storingIn: distances, observation: observation)
    }

    /// Writes minimum costs into a map initially containing nil at every vertex.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map
    ) {
        shortestDistances(from: source, in: graph, storingIn: &distances, observation: nil)
    }
}

extension IncidenceGraph {
    /// Computes minimum costs in a caller-supplied map initially containing nil at every vertex.
    @inlinable
    public func shortestDistances<Distance, Map: MutablePropertyMap<VertexDescriptor, Distance?>>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map,
        using algorithm: some ShortestDistancesAlgorithm<Self, Distance>
    ) -> Map {
        algorithm.shortestDistances(from: source, in: self, storingIn: emptyMap, observation: nil)
    }

    /// Writes minimum costs into the supplied map. Initially every vertex must map to nil.
    /// After the call, unreachable vertices still map to nil.
    @inlinable
    public func shortestDistances<Distance, Map: MutablePropertyMap<VertexDescriptor, Distance?>>(
        from source: VertexDescriptor,
        storingIn distances: inout Map,
        using algorithm: some ShortestDistancesAlgorithm<Self, Distance>
    ) {
        algorithm.shortestDistances(from: source, in: self, storingIn: &distances, observation: nil)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum cost from the source to each vertex reached by the strategy.
    @inlinable
    public func shortestDistances<Distance>(
        from source: VertexDescriptor,
        using algorithm: some ShortestDistancesAlgorithm<Self, Distance>
    ) -> [VertexDescriptor: Distance] {
        shortestDistances(from: source, storingIn: SparseDistances<VertexDescriptor, Distance>(), using: algorithm).values
    }
}

extension ObservedAlgorithm: ShortestDistancesAlgorithm where Base: ShortestDistancesAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Distance = Base.Distance

    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Base.Graph.VertexDescriptor, Base.Distance?>>(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Map {
        base.shortestDistances(from: source, in: graph, storingIn: emptyMap, observation: self.observation.followed(by: observation))
    }

    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Base.Graph.VertexDescriptor, Base.Distance?>>(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Base.Event>?
    ) {
        base.shortestDistances(from: source, in: graph, storingIn: &distances, observation: self.observation.followed(by: observation))
    }
}

@usableFromInline
struct SparseDistances<Vertex: Hashable, Distance>: MutablePropertyMap {
    @usableFromInline var values: [Vertex: Distance] = [:]
    @inlinable init() {}

    @inlinable subscript(vertex: Vertex) -> Distance? {
        get { values[vertex] }
        set { values[vertex] = newValue }
    }
}
