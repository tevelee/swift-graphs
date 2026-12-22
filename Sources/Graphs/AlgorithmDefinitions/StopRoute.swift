/// A route that makes every stop, in an order chosen to keep its cost low.
public struct StopRoute<Vertex, Edge, Cost> {
    /// The source, the stops in visiting order, and the destination if there is one.
    public let stops: [Vertex]
    /// The whole route. It can pass through other vertices, and through a stop more than once.
    public let path: Path<Vertex, Edge>
    /// The sum of the edge costs, or the number of edges if the route has no weight.
    public let cost: Cost
    /// Whether no order of the stops costs less. Local search does not know, so it reports false.
    public let isOptimal: Bool

    /// Creates a route from its parts.
    @inlinable
    public init(stops: [Vertex], path: Path<Vertex, Edge>, cost: Cost, isOptimal: Bool) {
        self.stops = stops
        self.path = path
        self.cost = cost
        self.isOptimal = isOptimal
    }
}

extension StopRoute: Sendable where Vertex: Sendable, Edge: Sendable, Cost: Sendable {}
extension StopRoute: Equatable where Vertex: Equatable, Edge: Equatable, Cost: Equatable {}
extension StopRoute: Hashable where Vertex: Hashable, Edge: Hashable, Cost: Hashable {}

/// How to choose the order of the stops on a route.
public struct StopOrderStrategy: Hashable, Sendable {
    @usableFromInline enum Kind: Sendable { case automatic, exact, localSearch }
    @usableFromInline let kind: Kind

    @usableFromInline init(kind: Kind) { self.kind = kind }

    /// Finds the best order for up to 12 stops, and improves a good one by local search for more.
    public static let automatic = Self(kind: .automatic)

    /// Finds the best order. Supports up to 16 stops, because every further stop takes more than twice the time and memory.
    ///
    /// - Complexity: O(2ᵏ · k²) time and O(2ᵏ · k) space for k stops, after the searches for the distances.
    public static let exact = Self(kind: .exact)

    /// Starts from a nearest-first order, then moves stops and reverses parts of the route while that makes it cheaper.
    ///
    /// It finds a route whenever there is one, usually within a few percent of the best. Use it for up to a few hundred stops.
    public static let localSearch = Self(kind: .localSearch)
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Finds a route with few edges that makes every stop, in any order.
    ///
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
    ///   - strategy: How to choose the order. By default, it is the best one for up to 12 stops.
    /// - Returns: The route, or nil if no order reaches every stop and the destination.
    @inlinable
    public func shortestRoute(
        from source: VertexDescriptor,
        to destination: VertexDescriptor? = nil,
        visiting stops: some Sequence<VertexDescriptor>,
        using strategy: StopOrderStrategy = .automatic
    ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Int>? {
        shortestRoute(from: source, to: destination, visiting: stops, using: strategy) { search(from: $0, using: .bfs()) }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Finds a cheap route that makes every stop, in any order.
        ///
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
        ///   - strategy: How to choose the order. By default, it is the best one for up to 12 stops.
        /// - Returns: The route, or nil if no order reaches every stop and the destination.
        @inlinable
        public func shortestRoute<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor? = nil,
            visiting stops: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, Weight>,
            using strategy: StopOrderStrategy = .automatic
        ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Weight.Distance>? {
            shortestRoute(from: source, to: destination, visiting: stops, using: strategy) {
                search(from: $0, using: .dijkstra(weight: weight))
            }
        }
    #endif

    /// Measures every leg with one search per stop, each of which ends once it has settled the others.
    @inlinable
    func shortestRoute<Search: SettledSearch>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor?,
        visiting stops: some Sequence<VertexDescriptor>,
        using strategy: StopOrderStrategy,
        search: (VertexDescriptor) -> Search
    ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Search.Element.SettledDistance>?
    where
        Search.Element.Vertex == VertexDescriptor, Search.Element.Edge == EdgeDescriptor,
        Search.Element.SettledDistance: AdditiveArithmetic & Comparable
    {
        let cancellation = GraphCancellation(Self.self)
        var known: Set = [source]
        if let destination { known.insert(destination) }
        let places = cancellation.collected(stops).filter { known.insert($0).inserted }
        let count = places.count

        // The last row is the source and the last column is the destination.
        let searches = (places + [source]).map { search($0).settledPaths() }
        var order = StopOrder<Search.Element.SettledDistance>(stopCount: count)
        for row in 0 ... count {
            for column in 0 ... count where row != column || row == count {
                guard !cancellation.hasRunOut else { return nil }
                if let place = column < count ? places[column] : destination {
                    order[row, column] = searches[row].distance(to: place)
                } else {
                    order[row, column] = .zero
                }
            }
        }
        guard let best = order.solve(strategy, cancellation: cancellation), !cancellation.hasRunOut else { return nil }

        var visited = [source]
        var vertices = [source]
        var edges: [EdgeDescriptor] = []
        var cost = Search.Element.SettledDistance.zero
        var row = count
        for column in best.order + [count] {
            guard let place = column < count ? places[column] : destination else { break }
            guard let leg = searches[row].path(to: place), let distance = order[row, column] else { return nil }
            visited.append(place)
            vertices += leg.vertices.dropFirst()
            edges += leg.edges
            cost += distance
            row = column
        }
        let path = Path(source: source, destination: visited[visited.count - 1], vertices: vertices, edges: edges)
        return StopRoute(stops: visited, path: path, cost: cost, isOptimal: best.isOptimal)
    }
}
