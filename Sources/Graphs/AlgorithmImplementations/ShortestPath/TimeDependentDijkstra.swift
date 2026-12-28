#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    extension ShortestPathAlgorithm {
        /// Supply the earliest possible arrival when ready at the given time, including waiting.
        /// The function must be nondecreasing (FIFO). Nil means no later service exists.
        @inlinable
        public static func timeDependentDijkstra<G, T>(departingAt time: T, arrival: @escaping (G.EdgeDescriptor, T) -> T?) -> Self
        where Self == TimeDependentDijkstra<G, T> {
            .init(departure: time, arrival: arrival)
        }
    }

    /// A label-setting search on absolute times. Observers receive each settled stop and time.
    public struct TimeDependentDijkstra<G: IncidenceGraph, Time: Comparable>: EarliestArrivalAlgorithm where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        /// Progress of a timetable search.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: VertexExaminedEvent, HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A stop and its earliest arrival time.
            case settled(vertex: G.VertexDescriptor, time: Time)

            /// Selects the settled stop.
            @inlinable
            public static func examinedVertex(from event: Self) -> G.VertexDescriptor? {
                switch event {
                    case .settled(let vertex, _): return vertex
                }
            }
        }

        /// Typed selectors for timetable searches.
        public enum EventCases {
            /// Selects each settled stop with its earliest arrival time.
            public static var settled: AlgorithmEventCase<Event, (vertex: G.VertexDescriptor, time: Time)> {
                .init { event in
                    switch event {
                        case .settled(let vertex, let time): return (vertex, time)
                    }
                }
            }
        }

        @usableFromInline let departure: Time
        @usableFromInline let arrival: (G.EdgeDescriptor, Time) -> Time?

        @inlinable
        init(departure: Time, arrival: @escaping (G.EdgeDescriptor, Time) -> Time?) {
            self.departure = departure
            self.arrival = arrival
        }

        /// Relaxes each leg using its actual departure time. The clock must never run backwards.
        @inlinable
        public func earliestArrival(
            from source: G.VertexDescriptor,
            until goal: (G.VertexDescriptor) -> Bool,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> (time: Time, path: GraphPath<G.VertexDescriptor, G.EdgeDescriptor>)? {
            let cancellation = GraphCancellation(G.self)
            guard !cancellation.hasRunOut else { return nil }
            var queue = HeapFrontier<G.VertexDescriptor, Time>()
            var times = SparsePropertyMap<G.VertexDescriptor, Time>()
            var parents = SparsePropertyMap<G.VertexDescriptor, G.EdgeDescriptor>()
            times[source] = departure
            queue.insert(source, at: departure)
            while let (vertex, time) = queue.next(in: times, cancellation: cancellation) {
                observation?.receive(.settled(vertex: vertex, time: time))
                guard !cancellation.hasRunOut else { return nil }
                if goal(vertex) {
                    guard !cancellation.hasRunOut, let path = GraphPath(from: source, to: vertex, in: graph, predecessor: { parents[$0] }) else { return nil }
                    return cancellation.hasRunOut ? nil : (time, path)
                }
                queue.relax(
                    along: graph.outgoingEdges(of: vertex),
                    in: graph,
                    distances: &times,
                    cancellation: cancellation,
                    candidate: { edge, _ in
                        guard let next = arrival(edge, time), !cancellation.hasRunOut else { return nil }
                        precondition(next >= time, "Arrival precedes departure")
                        return next
                    },
                    improved: { edge, next, _ in parents[next] = edge },
                    unchanged: { _, _, _ in }
                )
            }
            return nil
        }
    }

    extension TimeDependentDijkstra.Event: Sendable where G.VertexDescriptor: Sendable, Time: Sendable {}
#endif
