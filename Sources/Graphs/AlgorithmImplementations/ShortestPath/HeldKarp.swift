#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// The Held–Karp algorithm for the best order of the stops on a route.
    ///
    /// This is the travelling salesman problem with a fixed start and an optional end. The algorithm extends the cheapest route
    /// through each set of stops by one more stop, so it always finds the best order. The legs come from the search it is given.
    ///
    /// It supports up to 16 stops, because every further stop takes more than twice the time and memory. Use ``TwoOpt`` for more.
    ///
    /// - Complexity: O(2ᵏ · k²) time and O(2ᵏ · k) space for k stops, after one search per stop.
    public struct HeldKarp<Search: SearchAlgorithm>: StopRouteAlgorithm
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

        /// Creates the strategy from a search that settles the distances from each stop, such as breadth-first search or Dijkstra's algorithm.
        @inlinable
        public init(using search: Search) {
            self.search = search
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
            precondition(legs.places.count <= 16, "Held-Karp supports up to 16 stops. Use '.twoOpt' for more.")
            guard let order = legs.costs.heldKarp(cancellation), !cancellation.hasRunOut else { return nil }
            observation?.receive(.orderSelected(order.map { legs.places[$0] }))
            return legs.route(through: order, isOptimal: true)
        }
    }

    extension HeldKarp.Event: Sendable where Search.Graph.VertexDescriptor: Sendable, Search.SearchSequence.Element.SettledDistance: Sendable {}

    extension HeldKarp: Sendable where Search: Sendable {}

    extension StopOrder {
        /// Extends the cheapest route through each set of stops by one more stop (Held and Karp, 1962).
        @inlinable
        func heldKarp(_ cancellation: GraphCancellation) -> [Int]? {
            guard stopCount > 0 else { return self[0, 0] == nil ? nil : [] }
            let sets = 1 << stopCount
            // The cheapest route that makes the stops in a set and ends at one of them, and the stop before that one.
            var cheapest = [Cost?](repeating: nil, count: sets * stopCount)
            var previous = [UInt8](repeating: 0, count: sets * stopCount)
            for stop in 0 ..< stopCount { cheapest[(1 << stop) * stopCount + stop] = self[stopCount, stop] }
            for set in 1 ..< sets {
                guard !cancellation.hasRunOut else { return nil }
                for last in 0 ..< stopCount {
                    guard let cost = cheapest[set * stopCount + last] else { continue }
                    for next in 0 ..< stopCount where set & (1 << next) == 0 {
                        guard let leg = self[last, next] else { continue }
                        let index = (set | 1 << next) * stopCount + next
                        let total = cost + leg
                        if let known = cheapest[index], known <= total { continue }
                        cheapest[index] = total
                        previous[index] = UInt8(truncatingIfNeeded: last)
                    }
                }
            }

            var best: (cost: Cost, last: Int)?
            for last in 0 ..< stopCount {
                guard let cost = cheapest[(sets - 1) * stopCount + last], let leg = self[last, stopCount] else { continue }
                if let best, best.cost <= cost + leg { continue }
                best = (cost + leg, last)
            }
            guard var last = best?.last else { return nil }
            var set = sets - 1
            var order = [last]
            while order.count < stopCount {
                let before = Int(previous[set * stopCount + last])
                set &= ~(1 << last)
                order.append(before)
                last = before
            }
            order.reverse()
            return order
        }
    }
#endif
