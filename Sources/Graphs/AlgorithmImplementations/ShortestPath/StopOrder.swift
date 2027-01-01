#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// The cost of the leg between every two places on a route, from which a strategy chooses the order of the stops.
    ///
    /// Stops are numbered from zero. The number after the last stop is the source in a row, and the destination in a column.
    /// A route written as `[stopCount] + order + [stopCount]` therefore reads every leg the same way.
    @usableFromInline
    struct StopOrder<Cost: AdditiveArithmetic & Comparable> {
        @usableFromInline let stopCount: Int
        /// Nil where the column cannot be reached from the row.
        @usableFromInline var legs: [Cost?]

        @inlinable
        init(stopCount: Int) {
            self.stopCount = stopCount
            legs = Array(repeating: nil, count: (stopCount + 1) * (stopCount + 1))
        }

        @inlinable
        subscript(row: Int, column: Int) -> Cost? {
            get { legs[row * (stopCount + 1) + column] }
            set { legs[row * (stopCount + 1) + column] = newValue }
        }
    }

    /// The searches behind the legs of a route, shared by the strategies that choose the order of its stops.
    @usableFromInline
    struct StopLegs<Search: SearchAlgorithm>
    where
        Search.Graph.VertexDescriptor: Hashable,
        Search.SearchSequence: SettledSearch,
        Search.SearchSequence.Element.Vertex == Search.Graph.VertexDescriptor,
        Search.SearchSequence.Element.Edge == Search.Graph.EdgeDescriptor,
        Search.SearchSequence.Element.SettledDistance: AdditiveArithmetic & Comparable
    {
        @usableFromInline typealias Vertex = Search.Graph.VertexDescriptor
        @usableFromInline typealias Distance = Search.SearchSequence.Element.SettledDistance

        @usableFromInline let source: Vertex
        @usableFromInline let destination: Vertex?
        /// The stops in the order they were given, without repetitions and endpoints.
        @usableFromInline let places: [Vertex]
        /// One search per stop, followed by the one from the source.
        @usableFromInline let searches: [SettledPaths<Search.SearchSequence>]
        /// Orders that lose can cost more than the distance type holds, so their sums need more room than the result.
        @usableFromInline var costs: StopOrder<RelaxationDistance<Distance>>

        /// Measures every leg with one search per stop, each of which ends once it has settled the others.
        /// Returns nil if the task is cancelled.
        @inlinable
        init?(
            from source: Vertex,
            to destination: Vertex?,
            visiting stops: some Sequence<Vertex>,
            in graph: Search.Graph,
            using search: Search,
            measured: ((StopLeg<Vertex, Distance>) -> Void)?
        ) {
            let cancellation = GraphCancellation(Search.Graph.self)
            self.source = source
            self.destination = destination
            places = distinctStops(stops, from: source, to: destination, cancellation: cancellation)
            guard !cancellation.hasRunOut else { return nil }
            let count = places.count
            // Share only the outgoing edges. Each leg search keeps its own costs, limits and observations.
            let strategy = count > 0 && SearchRows<Search.Graph>.needsReplay ? sharingIncidences(of: search) ?? search : search
            var rows: [SettledPaths<Search.SearchSequence>] = []
            rows.reserveCapacity(count + 1)
            for place in places + [source] {
                rows.append(strategy.search(from: place, in: graph).settledPaths())
                guard !cancellation.hasRunOut else { return nil }
            }
            searches = rows
            costs = StopOrder(stopCount: count)
            for row in 0 ... count {
                for column in 0 ... count where row != column || row == count {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let place = column < count ? places[column] : destination else {
                        costs[row, column] = .zero
                        continue
                    }
                    let distance = searches[row].distance(to: place)
                    // An interrupted search cannot tell the observer that a place is unreachable.
                    guard !cancellation.hasRunOut else { return nil }
                    costs[row, column] = distance.map { RelaxationDistance($0) }
                    measured?(StopLeg(source: row < count ? places[row] : source, destination: place, distance: distance))
                }
            }
            guard !cancellation.hasRunOut else { return nil }
        }

        /// Joins the shortest paths between the stops. Returns nil if the cost does not fit the distance type or the task is cancelled.
        @inlinable
        func route(through order: [Int], isOptimal: Bool) -> StopRoute<Vertex, Search.Graph.EdgeDescriptor, Distance>? {
            let cancellation = GraphCancellation(Search.Graph.self)
            let count = places.count
            var visited = [source]
            var vertices = [source]
            var edges: [Search.Graph.EdgeDescriptor] = []
            var total = RelaxationDistance<Distance>.zero
            var row = count
            for column in order + [count] {
                guard !cancellation.hasRunOut else { return nil }
                guard let place = column < count ? places[column] : destination else { break }
                guard let leg = searches[row].path(to: place), let distance = costs[row, column] else { return nil }
                visited.append(place)
                vertices += leg.vertices.dropFirst()
                edges += leg.edges
                total += distance
                row = column
            }
            guard !cancellation.hasRunOut, case .finite(let cost) = total.cost else { return nil }
            let path = GraphPath(source: source, destination: visited[visited.count - 1], vertices: vertices, edges: edges)
            return StopRoute(stops: visited, path: path, cost: cost, isOptimal: isOptimal)
        }
    }

    /// Drops repeated stops and stops equal to an endpoint.
    @inlinable
    func distinctStops<Vertex: Hashable>(
        _ stops: some Sequence<Vertex>,
        from source: Vertex,
        to destination: Vertex?,
        cancellation: GraphCancellation
    ) -> [Vertex] {
        guard !cancellation.hasRunOut else { return [] }
        var known: Set = [source]
        if let destination, !cancellation.hasRunOut { known.insert(destination) }
        var places: [Vertex] = []
        cancellation.forEach(stops) { stop in
            if known.insert(stop).inserted { places.append(stop) }
        }
        return places
    }
#endif
