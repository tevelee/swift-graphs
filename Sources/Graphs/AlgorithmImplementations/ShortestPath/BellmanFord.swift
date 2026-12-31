#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension BellmanFord {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Details about a successful edge relaxation.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while Bellman-Ford runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex was examined during initialization.
            case vertexExamined(Vertex)
            /// An edge was examined for relaxation.
            case edgeExamined(Edge)
            /// An edge improved its destination's distance.
            case edgeRelaxed(Relaxation)
            /// An edge did not improve its destination's distance.
            case edgeNotRelaxed(Edge)
            /// An edge demonstrated a reachable negative cycle.
            case negativeCycleDetected(Edge)
            /// A relaxation iteration was completed.
            case relaxationIterationCompleted(Int)
        }

        /// Selectors for Bellman-Ford events.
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
            /// Selects detected negative-cycle edges.
            public static var negativeCycleDetected: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .negativeCycleDetected(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects completed relaxation iteration indices.
            public static var relaxationIterationCompleted: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .relaxationIterationCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
        }
    }

    extension BellmanFord.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Weight: Sendable {}

    /// One run of ``BellmanFord`` over a graph.
    @usableFromInline
    struct BellmanFordRun<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        @usableFromInline typealias Vertex = BellmanFord<Graph, Weight>.Vertex
        @usableFromInline typealias Edge = BellmanFord<Graph, Weight>.Edge
        @usableFromInline typealias Relaxation = BellmanFord<Graph, Weight>.Relaxation
        @usableFromInline typealias Event = BellmanFord<Graph, Weight>.Event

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

        @usableFromInline typealias Arc = (source: Int, edge: Edge, destination: Int)

        // Each row iterator owns its topology. Labels, weights and observations
        // still belong to the individual source search.
        @usableFromInline
        final class Listing {
            @usableFromInline let vertices: [Vertex]
            @usableFromInline var topology: (numbering: VertexNumbering<Vertex>, arcs: [Arc])?

            init(_ vertices: [Vertex]) { self.vertices = vertices }
        }

        @inlinable
        func shortestPathsFromSource(_ source: Vertex, listing: Listing?, observation: AlgorithmObservation<Event>?) -> Result {
            let cancellation = GraphCancellation(Graph.self)
            var numbering = listing?.topology?.numbering ?? .init()
            var order = listing?.vertices
            let isListed = listing?.topology != nil
            let undirected = !isListed && graph.isUndirected
            func initialize(_ vertex: Vertex) {
                observation?.receive(.vertexExamined(vertex))
                if !isListed && !cancellation.hasRunOut { numbering.insert(vertex, cancellation: cancellation) }
            }
            if let listing {
                if !isListed || observation != nil { cancellation.forEach(listing.vertices, initialize) }
            } else {
                order = graph.recordPathListing(initialize)
            }
            let vertexCount = numbering.count
            guard let index = numbering.number(ofSource: source, cancellation: cancellation) else { return .interrupted(from: source) }
            let start = CollectionOfOne(index)
            var labels = RelaxationLabels<Weight>(vertexCount: numbering.count, sources: start)

            var arcs: [Arc] = []
            if let topology = listing?.topology {
                arcs = topology.arcs
            } else {
                func add(_ edge: Edge, from: Vertex, to: Vertex) {
                    guard let u = cancellation.checkedRead(numbering.number(of: from)),
                        let v = cancellation.checkedRead(numbering.number(of: to))
                    else { return }
                    arcs.append((u, edge, v))
                }
                func addListed(_ edge: Edge) {
                    guard let from = graph.source(of: edge), !cancellation.hasRunOut, let to = graph.destination(of: edge) else { return }
                    add(edge, from: from, to: to)
                }
                func capture<G: EdgeListGraph>(_ list: G) -> Bool {
                    // Open the same graph's optional edge list. Match the visitor once per listing.
                    guard let visit = addListed as? (G.EdgeDescriptor) -> Void else { return false }
                    cancellation.forEach(list.edges(), visit)
                    return true
                }
                // Directed edge order determines which equal-cost path wins and the order of events.
                // Undirected listings omit the reverse incidences, which can have different costs.
                func captureDirectedEdges() -> Bool {
                    guard !undirected, let list = graph as? any EdgeListGraph else { return false }
                    return capture(list)
                }
                if !captureDirectedEdges() {
                    cancellation.forEach(numbering.vertices.prefix(vertexCount)) { from in
                        cancellation.forEach(graph.outgoingEdges(of: from)) { edge in
                            if let to = graph.destination(of: edge) { add(edge, from: from, to: to) }
                        }
                    }
                }
                if !cancellation.hasRunOut { listing?.topology = (numbering, arcs) }
            }
            guard !cancellation.hasRunOut else { return .interrupted(from: source) }
            let outcome = labels.relax(
                cancellation: cancellation,
                vertexCount: vertexCount,
                along: arcs,
                weight: { edgeWeight.costToExplore($0, graph) },
                examined: { observation?.receive(.edgeExamined($0)) },
                relaxed: { edge, cost in
                    if case .finite(let value) = cost { observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: value))) }
                },
                unchanged: { observation?.receive(.edgeNotRelaxed($0)) },
                passCompleted: { observation?.receive(.relaxationIterationCompleted($0)) }
            )
            guard !cancellation.hasRunOut else { return .interrupted(from: source) }
            var cycle: Edge?
            switch outcome {
                case .settled: break
                case .negativeCycle(let arc): cycle = arcs[arc].edge
                case .checkExactly(let weights, let repairRoutes):
                    var weighed: [(source: Int, weight: Weight, destination: Int)] = []
                    cancellation.forEach(arcs.indices) { index in
                        let arc = arcs[index]
                        // With a single vertex the cycle check can stop before the last edge.
                        let weight = index < weights.count ? weights[index] : edgeWeight.costToExplore(arc.edge, graph)
                        weighed.append((arc.source, weight, arc.destination))
                    }
                    switch labels.untangle(from: start, along: weighed, repairRoutes: repairRoutes, cancellation: cancellation) {
                        case .negativeCycle(let arc): cycle = arcs[arc].edge
                        case .arrivals(let arrivals):
                            cancellation.forEach(arrivals) { vertex, arc in
                                if case .finite(let value) = labels.cost(of: vertex) {
                                    observation?.receive(.edgeRelaxed(.init(edge: arcs[arc].edge, newCost: value)))
                                }
                            }
                        case nil: break
                    }
            }
            guard !cancellation.hasRunOut else { return .interrupted(from: source) }
            if let cycle { observation?.receive(.negativeCycleDetected(cycle)) }
            return labels.result(
                from: source,
                numbering: numbering,
                cancellation: cancellation,
                hasNegativeCycle: cycle != nil
            ) { arcs[$0].edge }.savingListing(order)
        }
    }

    extension BellmanFord.Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent, EdgeNotRelaxedEvent {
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
        public static func relaxation(from event: Self) -> BellmanFord.Relaxation? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }
#endif
