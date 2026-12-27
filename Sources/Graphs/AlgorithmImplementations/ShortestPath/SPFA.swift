#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import DequeModule

    extension SPFA {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Details about a successful edge relaxation.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while SPFA runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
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
    }

    extension SPFA.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Weight: Sendable {}

    /// One run of ``SPFA`` over a graph.
    @usableFromInline
    struct SPFARun<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        @usableFromInline typealias Vertex = SPFA<Graph, Weight>.Vertex
        @usableFromInline typealias Edge = SPFA<Graph, Weight>.Edge
        @usableFromInline typealias Relaxation = SPFA<Graph, Weight>.Relaxation
        @usableFromInline typealias Event = SPFA<Graph, Weight>.Event

        /// A result from the SPFA algorithm.
        ///
        /// Contains the computed distances, predecessor edges, and whether a negative cycle was detected.
        @usableFromInline struct Result {
            @usableFromInline let distances: [Vertex: Cost<Weight>]
            @usableFromInline let predecessors: [Vertex: Edge?]
            @usableFromInline let hasNegativeCycle: Bool

            @inlinable
            init(distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?], hasNegativeCycle: Bool) {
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
        init(
            on graph: Graph,
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.graph = graph
            self.edgeWeight = edgeWeight
        }

        @inlinable
        func shortestPathsFromSource(_ source: Vertex, observation: AlgorithmObservation<Event>? = nil) -> Result {
            shortestPathsFromSource(source, listing: nil, observation: observation)
        }

        // A row iterator shares topology across sources. A standalone search only
        // needs it until the queue drains. Never share labels, weights or events.
        @usableFromInline
        final class Listing {
            @usableFromInline let vertices: [Vertex]?
            @usableFromInline var numbering: VertexNumbering<Vertex>?
            @usableFromInline var ranges: [Range<Int>?] = []
            @usableFromInline var arcs: [(edge: Edge, destination: Int)] = []

            @inlinable init(_ vertices: [Vertex]? = nil) { self.vertices = vertices }

            /// Numbers every vertex the first time.
            @inlinable
            func numbering(of graph: Graph, cancellation: GraphCancellation) -> VertexNumbering<Vertex> {
                if let numbering { return numbering }
                var numbering = VertexNumbering<Vertex>()
                if let vertices {
                    numbering.reserveCapacity(vertices.count)
                    cancellation.forEach(vertices) { numbering.insert($0) }
                } else if !cancellation.hasRunOut {
                    let vertices = graph.vertices()
                    numbering.reserveCapacity(vertices.underestimatedCount)
                    cancellation.forEach(vertices) { numbering.insert($0) }
                }
                if !cancellation.hasRunOut { self.numbering = numbering }
                return numbering
            }

            @inlinable
            func examine(
                from vertex: Int,
                in graph: Graph,
                numbering: VertexNumbering<Vertex>,
                cancellation: GraphCancellation,
                visit: (Int) -> Bool
            ) {
                if let range = ranges[vertex] {
                    for index in range {
                        guard !cancellation.hasRunOut, visit(index) else { return }
                    }
                    return
                }

                // Deliver events as the row arrives, so interruption never pulls its suffix.
                guard !cancellation.hasRunOut else { return }
                let start = arcs.count
                var edges = graph.outgoingEdges(of: numbering.vertices[vertex]).makeIterator()
                while !cancellation.hasRunOut, let edge = edges.next() {
                    guard !cancellation.hasRunOut else { return }
                    guard let destination = graph.destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { return }
                    arcs.append((edge, numbering.number(of: destination)))
                    guard visit(arcs.count - 1) else { return }
                }
                if !cancellation.hasRunOut { ranges[vertex] = start ..< arcs.count }
            }
        }

        @inlinable
        func shortestPathsFromSource(_ source: Vertex, listing: Listing?, observation: AlgorithmObservation<Event>?) -> Result {
            let cancellation = GraphCancellation(Graph.self)
            let rows = listing ?? Listing()
            var numbering = rows.numbering(of: graph, cancellation: cancellation)
            let vertexCount = numbering.count
            let start = numbering.number(ofSource: source)
            if rows.ranges.count < numbering.count {
                rows.ranges += Array(repeating: nil, count: numbering.count - rows.ranges.count)
            }

            var labels = RelaxationLabels<Weight>(vertexCount: numbering.count, sources: CollectionOfOne(start))
            var queue: Deque<Int> = [start]
            var isPending = Array(repeating: false, count: numbering.count)
            var enqueues = Array(repeating: 0, count: numbering.count)
            isPending[start] = true
            enqueues[start] = 1

            // Rounding can enqueue vertices on a cycle again and again. Look for one after 8V, 16V, 32V…
            // visits, so that short searches need only the final check.
            let canRound = RelaxationLabels<Weight>.canRound
            var needsCycleChecks = false
            var visits = 0
            var nextCheck = 8 * vertexCount
            // The vertex before each one on its route.
            var previous = Array(repeating: -1, count: numbering.count)

            var hasNegativeCycle = false
            var isTangled = false
            while !cancellation.hasRunOut, let vertex = queue.popFirst() {
                isPending[vertex] = false
                observation?.receive(.vertexExamined(numbering.vertices[vertex]))
                guard !cancellation.hasRunOut, var distance = labels.distances[vertex] else { break }

                rows.examine(from: vertex, in: graph, numbering: numbering, cancellation: cancellation) { index in
                    let (edge, destination) = rows.arcs[index]
                    observation?.receive(.edgeExamined(edge))
                    guard !cancellation.hasRunOut else { return false }
                    let weight = edgeWeight.costToExplore(edge, graph)
                    guard !cancellation.hasRunOut else { return false }
                    if canRound, weight < .zero { needsCycleChecks = true }
                    guard destination >= 0, let candidate = labels.improvement(from: distance, to: destination, weight: weight) else {
                        if !cancellation.hasRunOut { observation?.receive(.edgeNotRelaxed(edge)) }
                        return true
                    }

                    // A negative self-loop changes the starting cost for later edges in this row.
                    if destination == vertex { distance = candidate }
                    labels.record(candidate, at: destination, along: index)
                    previous[destination] = vertex
                    guard !cancellation.hasRunOut else { return false }
                    if case .finite(let cost) = candidate.cost {
                        observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: cost)))
                    }
                    guard !cancellation.hasRunOut, !isPending[destination] else { return !cancellation.hasRunOut }
                    queue.append(destination)
                    isPending[destination] = true
                    enqueues[destination] += 1
                    guard enqueues[destination] > vertexCount else { return true }
                    // Finish this row. A graph may list its edges only once.
                    guard !canRound else {
                        isTangled = true
                        return true
                    }
                    observation?.receive(.negativeCycleDetected(numbering.vertices[destination]))
                    hasNegativeCycle = true
                    return false
                }
                visits += 1
                if needsCycleChecks, visits == nextCheck || queue.isEmpty {
                    nextCheck = 2 * visits
                    let cycle = RelaxationLabels<Weight>.predecessorCycle(vertexCount: numbering.count, cancellation: cancellation) { vertex in
                        previous[vertex] < 0 ? nil : previous[vertex]
                    }
                    if cycle != nil { isTangled = true }
                }
                if hasNegativeCycle || isTangled { break }
            }

            if isTangled {
                hasNegativeCycle = searchExactly(
                    from: start,
                    rows: rows,
                    numbering: numbering,
                    labels: &labels,
                    cancellation: cancellation,
                    observation: observation
                )
            }

            return Result(
                distances: numbering.numbers.mapValues { labels.cost(of: $0) },
                predecessors: labels.predecessors(of: numbering.vertices, cancellation: cancellation) { rows.arcs[$0].edge },
                hasNegativeCycle: hasNegativeCycle
            )
        }

        /// Replaces the routes with the ones that sums without rounding lead to.
        /// - Returns: Whether the search found a negative cycle.
        @inlinable
        func searchExactly(
            from source: Int,
            rows: Listing,
            numbering: VertexNumbering<Vertex>,
            labels: inout RelaxationLabels<Weight>,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            // Read every reachable row, reusing the ones the first search has seen.
            var arcs: [(source: Int, weight: Weight, destination: Int)] = []
            var offsets: [Int] = []
            var reached = [source]
            var seen = Array(repeating: false, count: numbering.count)
            seen[source] = true
            while !cancellation.hasRunOut, let vertex = reached.popLast() {
                rows.examine(from: vertex, in: graph, numbering: numbering, cancellation: cancellation) { index in
                    let (edge, destination) = rows.arcs[index]
                    arcs.append((vertex, edgeWeight.costToExplore(edge, graph), destination))
                    offsets.append(index)
                    if destination >= 0, !seen[destination] {
                        seen[destination] = true
                        reached.append(destination)
                    }
                    return true
                }
            }
            switch labels.untangle(from: CollectionOfOne(source), along: arcs, cancellation: cancellation) {
                case .negativeCycle(let arc):
                    observation?.receive(.negativeCycleDetected(numbering.vertices[arcs[arc].destination]))
                    return true
                case .arrivals(let arrivals):
                    cancellation.forEach(arrivals) { vertex, arc in
                        labels.arrivals[vertex] = offsets[arc]
                        if case .finite(let cost) = labels.cost(of: vertex) {
                            observation?.receive(.edgeRelaxed(.init(edge: rows.arcs[offsets[arc]].edge, newCost: cost)))
                        }
                    }
                    return false
                case nil: return false
            }
        }
    }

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
