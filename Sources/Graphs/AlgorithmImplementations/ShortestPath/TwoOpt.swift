#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Improves an order of the stops on a route with 2-opt and Or-opt moves.
    ///
    /// This is a heuristic for the travelling salesman problem with a fixed start and an optional end. It starts from a nearest
    /// neighbor order, then reverses sections of the route (2-opt) and moves a few consecutive stops elsewhere (Or-opt) while that
    /// makes it cheaper. Distances can differ in each direction. The legs come from the search it is given.
    ///
    /// It finds a route whenever there is one, usually within a few percent of the best. Use it for up to a few hundred stops,
    /// and ``HeldKarp`` for the best order of a few. If the search limits each leg, as `withinCost(_:)` does, it can miss
    /// a route that ``HeldKarp`` finds.
    ///
    /// - Complexity: One search per stop, then O(k²) time for each pass over the moves of k stops, and at least as much again for each improvement.
    public struct TwoOpt<Search: SearchAlgorithm>: StopRouteAlgorithm
    where
        Search.Graph.VertexDescriptor: Hashable,
        Search.SearchSequence: SettledSearch,
        Search.SearchSequence.Element.Vertex == Search.Graph.VertexDescriptor,
        Search.SearchSequence.Element.Edge == Search.Graph.EdgeDescriptor,
        Search.SearchSequence.Element.SettledDistance: AdditiveArithmetic & Comparable
    {
        /// The graph supplying the original descriptors.
        public typealias Graph = Search.Graph
        /// The type in which the search measures distances.
        public typealias Weight = Search.SearchSequence.Element.SettledDistance
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor

        /// An event emitted while the order of the stops is chosen.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The distance between two places on the route was measured. It is nil if there is no path.
            case legMeasured(StopLeg<Vertex, Weight>)
            /// The search for improvements started from this order. It can still contain stops that are out of reach.
            case orderStarted([Vertex])
            /// Reversing a section made the route cheaper. The payload is the new order.
            case sectionReversed([Vertex])
            /// Moving a few consecutive stops made the route cheaper. The payload is the new order.
            case stopsRelocated([Vertex])
            /// The order of the stops was chosen. The endpoints are left out.
            case orderSelected([Vertex])
        }

        /// Selectors for the events.
        public enum EventCases {
            /// Selects measured legs.
            public static var legMeasured: AlgorithmEventCase<Event, StopLeg<Vertex, Weight>> {
                .init {
                    guard case .legMeasured(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the orders that the search starts from.
            public static var orderStarted: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .orderStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the orders reached by a reversal.
            public static var sectionReversed: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .sectionReversed(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the orders reached by moving stops.
            public static var stopsRelocated: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .stopsRelocated(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the chosen order.
            public static var orderSelected: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .orderSelected(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The search that measures the distances from each stop.
        public let search: Search
        /// The most consecutive stops that move together. Zero leaves only the reversals of 2-opt.
        public let maximumRelocation: Int

        /// Creates the strategy from a search that settles the distances from each stop, such as breadth-first search or Dijkstra's algorithm.
        @inlinable
        public init(using search: Search) {
            self.init(search: search, maximumRelocation: 3)
        }

        @inlinable
        init(search: Search, maximumRelocation: Int) {
            self.search = search
            self.maximumRelocation = maximumRelocation
        }

        /// Limits how many consecutive stops move together. The default is three, and zero leaves only the reversals of 2-opt.
        @inlinable
        public func relocatingStops(upTo count: Int) -> Self {
            precondition(count >= 0, "The number of stops that move together cannot be negative")
            return .init(search: search, maximumRelocation: count)
        }

        @inlinable
        public func shortestRoute(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor?,
            visiting stops: some Sequence<Graph.VertexDescriptor>,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> StopRoute<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>? {
            let cancellation = GraphCancellation(Graph.self)
            let measured = observation.map { observation in { (leg: StopLeg<Vertex, Weight>) in observation.receive(.legMeasured(leg)) } }
            guard
                let legs = StopLegs(from: source, to: destination, visiting: stops, in: graph, using: search, measured: measured)
            else { return nil }
            let report = observation.map { observation in
                { (change: StopOrderChange, order: ArraySlice<Int>) in
                    let stops = order.map { legs.places[$0] }
                    switch change {
                        case .start: observation.receive(.orderStarted(stops))
                        case .reversal: observation.receive(.sectionReversed(stops))
                        case .relocation: observation.receive(.stopsRelocated(stops))
                    }
                }
            }
            guard
                let order = legs.costs.twoOpt(relocatingUpTo: maximumRelocation, cancellation: cancellation, report: report),
                !cancellation.hasRunOut
            else { return nil }
            observation?.receive(.orderSelected(order.map { legs.places[$0] }))
            return legs.route(through: order, isOptimal: false)
        }
    }

    extension TwoOpt.Event: Sendable where Search.Graph.VertexDescriptor: Sendable, Search.SearchSequence.Element.SettledDistance: Sendable {}

    extension TwoOpt: Sendable where Search: Sendable {}

    /// How an order of the stops came about.
    @usableFromInline
    enum StopOrderChange { case start, reversal, relocation }

    extension StopOrder {
        /// Compares routes by their missing legs first, so a move never trades a possible route for an impossible one.
        @usableFromInline
        struct Score: Comparable {
            @usableFromInline var missing = 0
            @usableFromInline var cost = Cost.zero

            @inlinable init() {}

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.missing == rhs.missing ? lhs.cost < rhs.cost : lhs.missing < rhs.missing
            }

            @inlinable
            mutating func add(_ leg: Cost?) {
                if let leg { cost += leg } else { missing += 1 }
            }

            @inlinable
            func adding(_ legs: Cost?...) -> Self {
                var sum = self
                for leg in legs { sum.add(leg) }
                return sum
            }
        }

        /// The cost of consecutive legs.
        @inlinable
        func score(_ route: [Int]) -> Score {
            var score = Score()
            for index in route.indices.dropLast() { score.add(self[route[index], route[index + 1]]) }
            return score
        }

        /// Improves two orders and returns the cheaper one. It finds an order whenever there is one, unless legs are limited.
        @inlinable
        func twoOpt(
            relocatingUpTo maximumRelocation: Int,
            cancellation: GraphCancellation,
            report: ((StopOrderChange, ArraySlice<Int>) -> Void)?
        ) -> [Int]? {
            // Without a limit, reaching a stop also reaches everything beyond it. If any order works then, sorting by the number of
            // stops within reach does. A limit on each leg can leave legs missing here, and the moves below remove those first.
            var reach: [Int] = []
            for row in 0 ..< stopCount {
                guard !cancellation.hasRunOut else { return nil }
                reach.append((0 ..< stopCount).reduce(0) { self[row, $1] == nil ? $0 : $0 + 1 })
            }
            let possible = [stopCount] + cancellation.sorted(0 ..< stopCount) { (reach[$1], $0) < (reach[$0], $1) } + [stopCount]
            guard !cancellation.hasRunOut else { return nil }
            let first = improved(possible, relocatingUpTo: maximumRelocation, cancellation: cancellation, report: report)
            guard !cancellation.hasRunOut, let nearest = nearestFirst(cancellation) else { return nil }
            let second = improved(nearest, relocatingUpTo: maximumRelocation, cancellation: cancellation, report: report)
            guard !cancellation.hasRunOut else { return nil }
            let best = score(second) < score(first) ? second : first
            return cancellation.hasRunOut || score(best).missing > 0 ? nil : Array(best[1 ..< stopCount + 1])
        }

        @inlinable
        func nearestFirst(_ cancellation: GraphCancellation) -> [Int]? {
            var route = [stopCount]
            var waiting = Array(0 ..< stopCount)
            while !waiting.isEmpty {
                guard !cancellation.hasRunOut else { return nil }
                var nearest = 0
                for index in waiting.indices.dropFirst() {
                    guard let leg = self[route[route.count - 1], waiting[index]] else { continue }
                    if let known = self[route[route.count - 1], waiting[nearest]], known <= leg { continue }
                    nearest = index
                }
                route.append(waiting.remove(at: nearest))
            }
            return cancellation.hasRunOut ? nil : route + [stopCount]
        }

        /// Applies moves until none makes the route cheaper.
        @inlinable
        func improved(
            _ start: [Int],
            relocatingUpTo maximumRelocation: Int,
            cancellation: GraphCancellation,
            report: ((StopOrderChange, ArraySlice<Int>) -> Void)?
        ) -> [Int] {
            var route = start
            var best = score(route)
            guard !cancellation.hasRunOut else { return route }
            report?(.start, route[1 ..< stopCount + 1])
            // Rounding can make a move look cheaper than it is. Comparing whole routes makes sure that the search ends.
            func accept(_ candidate: [Int], _ change: StopOrderChange) -> Bool {
                let score = score(candidate)
                guard score < best, !cancellation.hasRunOut else { return false }
                route = candidate
                best = score
                report?(change, route[1 ..< stopCount + 1])
                return true
            }
            var isImproving = true
            while isImproving {
                isImproving = false
                for first in 1 ..< max(1, stopCount) {
                    guard !cancellation.hasRunOut else { return route }
                    if let last = reversal(of: route, from: first) {
                        var candidate = route
                        candidate[first ... last].reverse()
                        if accept(candidate, .reversal) { isImproving = true }
                    }
                }
                for length in 1 ..< min(maximumRelocation, max(stopCount - 1, 0)) + 1 {
                    for first in 1 ... stopCount - length + 1 {
                        guard !cancellation.hasRunOut else { return route }
                        if let candidate = relocation(of: first ..< first + length, in: route), accept(candidate, .relocation) { isImproving = true }
                    }
                }
            }
            return route
        }

        /// Finds a part starting at `first` that costs less in reverse. The legs inside it can differ in each direction.
        @inlinable
        func reversal(of route: [Int], from first: Int) -> Int? {
            var forward = Score()
            var backward = Score()
            for last in first + 1 ... stopCount {
                forward.add(self[route[last - 1], route[last]])
                backward.add(self[route[last], route[last - 1]])
                let old = forward.adding(self[route[first - 1], route[first]], self[route[last], route[last + 1]])
                let new = backward.adding(self[route[first - 1], route[last]], self[route[first], route[last + 1]])
                if new < old { return last }
            }
            return nil
        }

        /// Moves a few consecutive stops to a cheaper place on the route, in either direction.
        @inlinable
        func relocation(of part: Range<Int>, in route: [Int]) -> [Int]? {
            let stops = Array(route[part])
            var rest = route
            rest.removeSubrange(part)
            let gap = part.lowerBound - 1
            let current = score(stops).adding(self[route[gap], stops[0]], self[stops[stops.count - 1], route[part.upperBound]])
            for stops in stops.count == 1 ? [stops] : [stops, stops.reversed()] {
                let moved = score(stops).adding(self[rest[gap], rest[gap + 1]])
                for index in rest.indices.dropLast() where index != gap {
                    let old = current.adding(self[rest[index], rest[index + 1]])
                    let new = moved.adding(self[rest[index], stops[0]], self[stops[stops.count - 1], rest[index + 1]])
                    guard new < old else { continue }
                    rest.insert(contentsOf: stops, at: index + 1)
                    return rest
                }
            }
            return nil
        }
    }
#endif
