/// A route that makes every stop, in an order chosen to keep its cost low.
public struct StopRoute<Vertex, Edge, Cost> {
    /// The source, the stops in visiting order, and the destination if there is one.
    public let stops: [Vertex]
    /// The whole route. It can pass through other vertices, and through a stop more than once.
    public let path: GraphPath<Vertex, Edge>
    /// The sum of the edge costs, or the number of edges if the route has no weight.
    public let cost: Cost
    /// Whether no order of the stops costs less. A heuristic such as ``TwoOpt`` does not know, so it reports false.
    public let isOptimal: Bool

    /// Creates a route from its parts.
    @inlinable
    public init(stops: [Vertex], path: GraphPath<Vertex, Edge>, cost: Cost, isOptimal: Bool) {
        self.stops = stops
        self.path = path
        self.cost = cost
        self.isOptimal = isOptimal
    }
}

extension StopRoute: Sendable where Vertex: Sendable, Edge: Sendable, Cost: Sendable {}
extension StopRoute: Equatable where Vertex: Equatable, Edge: Equatable, Cost: Equatable {}
extension StopRoute: Hashable where Vertex: Hashable, Edge: Hashable, Cost: Hashable {}

/// The way between two places on a route.
public struct StopLeg<Vertex, Distance> {
    /// The start of the leg.
    public let source: Vertex
    /// The end of the leg.
    public let destination: Vertex
    /// The shortest distance, or nil if there is no path.
    public let distance: Distance?

    /// Creates a leg from its parts.
    @inlinable
    public init(source: Vertex, destination: Vertex, distance: Distance?) {
        self.source = source
        self.destination = destination
        self.distance = distance
    }
}

extension StopLeg: Sendable where Vertex: Sendable, Distance: Sendable {}
extension StopLeg: Equatable where Vertex: Equatable, Distance: Equatable {}
extension StopLeg: Hashable where Vertex: Hashable, Distance: Hashable {}

/// Chooses the order of the stops on a route that keeps its cost low.
///
/// A round trip is the travelling salesman problem over the stops. Here the route can also end elsewhere, and can pass through
/// a place more than once on the way.
///
/// ``HeldKarp`` finds the best order of a few stops. ``TwoOpt`` finds a good order of many.
/// With breadth-first search or Dijkstra’s algorithm, both strategies share single-pass outgoing
/// edges across searches. Keep the graph stable during the query. Retaining those edges can take
/// O(V + E) additional space.
public protocol StopRouteAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The type in which the cost of the route adds up.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds a route that makes every stop, in any order.
    ///
    /// - Parameters:
    ///   - source: The start of the route.
    ///   - destination: The end of the route, or nil to end at any stop.
    ///   - stops: The vertices to visit. Repeated stops and stops equal to an endpoint count once.
    ///   - graph: The graph to search in.
    ///   - observation: An optional algorithm observation.
    /// - Returns: The route, or nil if no order reaches every stop and the destination.
    func shortestRoute(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor?,
        visiting stops: some Sequence<Graph.VertexDescriptor>,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> StopRoute<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>?
}

extension StopRouteAlgorithm {
    /// Finds a route without observing algorithm events.
    @inlinable
    public func shortestRoute(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor? = nil,
        visiting stops: some Sequence<Graph.VertexDescriptor>,
        in graph: Graph
    ) -> StopRoute<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>? {
        shortestRoute(from: source, to: destination, visiting: stops, in: graph, observation: nil)
    }
}

extension ObservedAlgorithm: StopRouteAlgorithm where Base: StopRouteAlgorithm {
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(StopRouteAlgorithm, Weight)
        public typealias StopRouteWeight = Base.Weight
    #endif
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    @inlinable
    public func shortestRoute(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor?,
        visiting stops: some Sequence<Base.Graph.VertexDescriptor>,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> StopRoute<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight>? {
        withObservation(observation) { base, combined in
            base.shortestRoute(from: source, to: destination, visiting: stops, in: graph, observation: combined)
        }
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Finds a route visiting every stop. The Pathfinding trait provides
    /// `.heldKarp(using:)` to find the best order for up to 16 stops.
    ///
    /// Pass the source as the destination for a round trip, or leave the destination out to end at whichever stop is best.
    ///
    /// ```swift
    /// let round = roads.shortestRoute(from: "Depot", to: "Depot", visiting: customers, using: .heldKarp(weight: .value))
    /// ```
    ///
    /// - Parameters:
    ///   - source: The start of the route.
    ///   - destination: The end of the route, or nil to end at any stop.
    ///   - stops: The vertices to visit. Repeated stops and stops equal to an endpoint count once.
    ///   - algorithm: The algorithm that chooses the order.
    /// - Returns: The route, or nil if no order reaches every stop and the destination.
    @inlinable
    public func shortestRoute<Weight: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor? = nil,
        visiting stops: some Sequence<VertexDescriptor>,
        using algorithm: some StopRouteAlgorithm<Self, Weight>
    ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Weight>? {
        algorithm.shortestRoute(from: source, to: destination, visiting: stops, in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Finds a route with few edges that makes every stop, in any order.
        ///
        /// The order is the best one for up to 12 stops, found with ``HeldKarp``. Longer lists get a good order from ``TwoOpt``.
        /// Pass the source as the destination for a round trip, or leave the destination out to end at whichever stop is best.
        ///
        /// ```swift
        /// let tour = maze.shortestRoute(from: start, to: start, visiting: keys)
        /// ```
        ///
        /// - Parameters:
        ///   - source: The start of the route.
        ///   - destination: The end of the route, or nil to end at any stop.
        ///   - stops: The vertices to visit. Repeated stops and stops equal to an endpoint count once.
        /// - Returns: The route, or nil if no order reaches every stop and the destination.
        @inlinable
        public func shortestRoute(
            from source: VertexDescriptor,
            to destination: VertexDescriptor? = nil,
            visiting stops: some Sequence<VertexDescriptor>
        ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Int>? {
            let places = distinctStops(stops, from: source, to: destination, cancellation: GraphCancellation(Self.self))
            guard places.count > 12 else {
                return shortestRoute(from: source, to: destination, visiting: places, using: .heldKarp(using: .bfs()))
            }
            return shortestRoute(from: source, to: destination, visiting: places, using: .twoOpt(using: .bfs()))
        }

        /// Finds a cheap route that makes every stop, in any order.
        ///
        /// The order is the best one for up to 12 stops, found with ``HeldKarp``. Longer lists get a good order from ``TwoOpt``.
        /// Pass the source as the destination for a round trip, or leave the destination out to end at whichever stop is best.
        ///
        /// ```swift
        /// let round = roads.shortestRoute(from: "Depot", to: "Depot", visiting: customers, weight: .value)
        /// ```
        ///
        /// The route between two stops is a shortest path found with Dijkstra's algorithm. Mark weights of a signed type with
        /// ``CostDefinition/nonnegative(_:)``.
        ///
        /// - Parameters:
        ///   - source: The start of the route.
        ///   - destination: The end of the route, or nil to end at any stop.
        ///   - stops: The vertices to visit. Repeated stops and stops equal to an endpoint count once.
        ///   - weight: The cost of each edge.
        /// - Returns: The route, or nil if no order reaches every stop and the destination.
        @inlinable
        public func shortestRoute<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor? = nil,
            visiting stops: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, Weight>
        ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Weight.Distance>? {
            let places = distinctStops(stops, from: source, to: destination, cancellation: GraphCancellation(Self.self))
            guard places.count > 12 else {
                return shortestRoute(from: source, to: destination, visiting: places, using: .heldKarp(weight: weight))
            }
            return shortestRoute(from: source, to: destination, visiting: places, using: .twoOpt(weight: weight))
        }
    }
#endif
