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
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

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
                .edgeNotRelaxed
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

        @usableFromInline typealias Result = SingleSourceShortestPaths<Vertex, Edge, Weight>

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
            @usableFromInline var vertices: [Vertex]?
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
                    cancellation.forEach(vertices) { numbering.insert($0, cancellation: cancellation) }
                } else if !cancellation.hasRunOut {
                    vertices = graph.recordPathListing { numbering.insert($0, cancellation: cancellation) }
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
                    guard let target = cancellation.checkedRead(numbering.number(of: destination)) else { return }
                    arcs.append((edge, target))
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
            guard let start = numbering.number(ofSource: source, cancellation: cancellation) else { return .interrupted(from: source) }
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
                    guard let weight = cancellation.checkedRead(edgeWeight.costToExplore(edge, graph)) else { return false }
                    if canRound, weight < .zero { needsCycleChecks = true }
                    guard !cancellation.hasRunOut else { return false }
                    guard destination >= 0, let candidate = labels.improvement(from: distance, to: destination, weight: weight, cancellation: cancellation)
                    else {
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
                guard !cancellation.hasRunOut else { return .interrupted(from: source) }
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

            if isTangled || (needsCycleChecks && labels.roundedUp) {
                hasNegativeCycle = searchExactly(
                    from: start,
                    rows: rows,
                    numbering: numbering,
                    labels: &labels,
                    repairRoutes: isTangled,
                    cancellation: cancellation,
                    observation: observation
                )
            }

            return labels.result(
                from: source,
                numbering: numbering,
                cancellation: cancellation,
                hasNegativeCycle: hasNegativeCycle
            ) { rows.arcs[$0].edge }.savingListing(rows.vertices)
        }

        /// Checks for a negative cycle and repairs cyclic predecessor chains.
        /// - Returns: Whether the search found a negative cycle.
        @inlinable
        func searchExactly(
            from source: Int,
            rows: Listing,
            numbering: VertexNumbering<Vertex>,
            labels: inout RelaxationLabels<Weight>,
            repairRoutes: Bool,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            if !repairRoutes {
                let arc = labels.hiddenCycle(
                    cancellation: cancellation,
                    outgoing: { rows.ranges[$0] ?? 0 ..< 0 },
                    destination: { rows.arcs[$0].destination },
                    weight: { edgeWeight.costToExplore(rows.arcs[$0].edge, graph) }
                )
                guard let arc, !cancellation.hasRunOut else { return false }
                observation?.receive(.negativeCycleDetected(numbering.vertices[rows.arcs[arc].destination]))
                return true
            }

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

    extension SPFA.Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent, EdgeNotRelaxedEvent {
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

        /// Returns the edge that did not improve the distance.
        @inlinable
        public static func unrelaxedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeNotRelaxed(let edge) = event else { return nil }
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
