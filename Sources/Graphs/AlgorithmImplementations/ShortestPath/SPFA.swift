#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import DequeModule

    /// The Shortest Path Faster Algorithm (SPFA) for finding shortest paths in graphs with negative edge weights.
    ///
    /// SPFA is a queue-based optimization of Bellman-Ford. Instead of iterating over all edges V-1 times,
    /// it maintains a FIFO queue of vertices whose distances were updated, relaxing only their outgoing edges.
    /// Each reachable row is read once. Repeated examinations reuse the edges and destinations
    /// but still evaluate the weight and send events in queue order.
    /// Average case O(V + E), worst case O(VE + V). Uses O(V + E) auxiliary space.
    public struct SPFA<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        public typealias Vertex = Graph.VertexDescriptor
        public typealias Edge = Graph.EdgeDescriptor
        /// Details about a successful edge relaxation.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while SPFA runs.
        public enum Event {
            /// A dequeued vertex was examined.
            case vertexExamined(Vertex)
            /// An outgoing edge was examined.
            case edgeExamined(Edge)
            /// An edge improved its destination's distance.
            case edgeRelaxed(Relaxation)
            /// An edge did not improve its destination's distance.
            case edgeNotRelaxed(Edge)
            /// A vertex exceeded the enqueue limit, indicating a negative cycle.
            case negativeCycleDetected(Vertex)
        }

        /// Selectors for SPFA events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .vertexExamined
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects successful edge relaxations.
            public static var edgeRelaxed: AlgorithmEventCase<Event, Relaxation> {
                .edgeRelaxed
            }
            /// Selects edges that were not relaxed.
            public static var edgeNotRelaxed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeNotRelaxed(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects vertices that indicated a negative cycle.
            public static var negativeCycleDetected: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .negativeCycleDetected(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// A result from the SPFA algorithm.
        ///
        /// Contains the computed distances, predecessor edges, and whether a negative cycle was detected.
        public struct Result {
            public let distances: [Vertex: Cost<Weight>]
            public let predecessors: [Vertex: Edge?]
            public let hasNegativeCycle: Bool

            @inlinable
            public init(distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?], hasNegativeCycle: Bool) {
                self.distances = distances
                self.predecessors = predecessors
                self.hasNegativeCycle = hasNegativeCycle
            }
        }

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        @inlinable
        public init(
            on graph: Graph,
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.graph = graph
            self.edgeWeight = edgeWeight
        }

        @inlinable
        public func shortestPathsFromSource(_ source: Vertex, observation: AlgorithmObservation<Event>? = nil) -> Result {
            shortestPathsFromSource(source, listing: nil, observation: observation)
        }

        // A row iterator shares topology across sources. A standalone search only
        // needs it until the queue drains. Never share labels, weights or events.
        @usableFromInline
        final class Listing {
            @usableFromInline let vertices: [Vertex]?
            @usableFromInline var ranges: [Vertex: Range<Int>] = [:]
            @usableFromInline var arcs: [(edge: Edge, destination: Vertex)] = []

            @inlinable init(_ vertices: [Vertex]? = nil) { self.vertices = vertices }

            @inlinable
            func examine(
                from vertex: Vertex,
                in graph: Graph,
                cancellation: GraphCancellation,
                visit: (Edge, Vertex) -> Bool
            ) {
                if let range = ranges[vertex] {
                    for index in range {
                        guard !cancellation.hasRunOut else { return }
                        let arc = arcs[index]
                        guard visit(arc.edge, arc.destination) else { return }
                    }
                    return
                }

                // Deliver events as the row arrives, so interruption never pulls its suffix.
                guard !cancellation.hasRunOut else { return }
                let start = arcs.count
                var edges = graph.outgoingEdges(of: vertex).makeIterator()
                while !cancellation.hasRunOut, let edge = edges.next() {
                    guard !cancellation.hasRunOut else { return }
                    guard let destination = graph.destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { return }
                    arcs.append((edge, destination))
                    guard visit(edge, destination) else { return }
                }
                if !cancellation.hasRunOut { ranges[vertex] = start ..< arcs.count }
            }
        }

        @inlinable
        func shortestPathsFromSource(_ source: Vertex, listing: Listing?, observation: AlgorithmObservation<Event>?) -> Result {
            var labels = RelaxationLabels<Vertex, Weight>()
            var predecessors: [Vertex: Edge?] = [:]

            let cancellation = GraphCancellation(Graph.self)
            func initialize(_ vertex: Vertex) {
                labels.costs[vertex] = .infinite
            }
            if let vertices = listing?.vertices {
                labels.costs.reserveCapacity(vertices.count)
                cancellation.forEach(vertices, initialize)
            } else if !cancellation.hasRunOut {
                let vertices = graph.vertices()
                labels.costs.reserveCapacity(vertices.underestimatedCount)
                cancellation.forEach(vertices, initialize)
            }
            let vertexCount = labels.costs.count
            labels.costs[source] = .finite(.zero)

            // Only distances cover the whole listing. Start the three sparse tables
            // at a fraction of that size and grow once if the component fills it.
            let capacity = min(vertexCount, max(64, vertexCount / 64))
            var queue: Deque<Vertex> = []
            var enqueues = DictionaryPropertyMap<Vertex, (pending: Bool, count: Int)>(Dictionary(minimumCapacity: capacity), defaultValue: (false, 0))
            predecessors.reserveCapacity(capacity)

            queue.append(source)
            enqueues[source] = (true, 1)

            let rows = listing ?? Listing()
            rows.ranges.reserveCapacity(capacity)
            var hasNegativeCycle = false
            while !cancellation.hasRunOut, let vertex = queue.popFirst() {
                enqueues[vertex].pending = false
                guard !cancellation.hasRunOut else { break }
                observation?.receive(.vertexExamined(vertex))
                guard !cancellation.hasRunOut, var start = labels.distance(to: vertex), !cancellation.hasRunOut else { break }

                rows.examine(from: vertex, in: graph, cancellation: cancellation) { edge, destination in
                    observation?.receive(.edgeExamined(edge))
                    guard !cancellation.hasRunOut else { return false }
                    let weight = edgeWeight.costToExplore(edge, graph)
                    guard !cancellation.hasRunOut else { return false }
                    guard let candidate = labels.improvement(startingAt: start, to: destination, weight: weight) else {
                        if !cancellation.hasRunOut { observation?.receive(.edgeNotRelaxed(edge)) }
                        return true
                    }

                    // A negative self-loop changes the starting cost for later edges in this row.
                    if destination == vertex { start = candidate }
                    labels.record(candidate, at: destination)
                    predecessors[destination] = edge
                    guard !cancellation.hasRunOut else { return false }
                    if case .finite(let cost) = candidate.cost {
                        observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: cost)))
                    }
                    guard !cancellation.hasRunOut else { return false }
                    let state = enqueues[destination]
                    if !state.pending {
                        queue.append(destination)
                        let count = state.count + 1
                        enqueues[destination] = (true, count)
                        // A first enqueue adds one predecessor. Later improvements
                        // must not repeat the reservation while the count is unchanged.
                        if count == 1, predecessors.count == capacity, capacity < vertexCount {
                            guard !cancellation.hasRunOut else { return false }
                            predecessors.reserveCapacity(vertexCount)
                            guard !cancellation.hasRunOut else { return false }
                            enqueues.values.reserveCapacity(vertexCount)
                            guard !cancellation.hasRunOut else { return false }
                            rows.ranges.reserveCapacity(vertexCount)
                        }
                        if count > vertexCount && !cancellation.hasRunOut {
                            observation?.receive(.negativeCycleDetected(destination))
                            hasNegativeCycle = true
                            return false
                        }
                    }
                    return true
                }
                if hasNegativeCycle { break }
            }

            return Result(
                distances: labels.costs,
                predecessors: predecessors,
                hasNegativeCycle: hasNegativeCycle
            )
        }

    }

    extension SPFA: AlgorithmObserving {}

    extension SPFA.Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent {
        /// Returns the examined vertex carried by the event.
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        /// Returns the examined edge carried by the event.
        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }

        /// Returns successful edge-relaxation details carried by the event.
        @inlinable
        public static func relaxation(from event: Self) -> SPFA.Relaxation? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }
#endif
