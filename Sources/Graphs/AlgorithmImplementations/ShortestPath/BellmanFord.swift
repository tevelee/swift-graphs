#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// The Bellman-Ford algorithm for finding shortest paths in graphs with negative edge weights.
    ///
    /// Bellman-Ford can handle graphs with negative edge weights and detects negative cycles.
    /// It has a time complexity of O(VE) where V is the number of vertices and E is the number of edges.
    public struct BellmanFord<
        Graph: IncidenceGraph & EdgeListGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        public typealias Vertex = Graph.VertexDescriptor
        public typealias Edge = Graph.EdgeDescriptor
        /// Details about a successful edge relaxation.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while Bellman-Ford runs.
        public enum Event {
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
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects successful edge relaxations.
            public static var edgeRelaxed: AlgorithmEventCase<Event, Relaxation> {
                .init {
                    guard case .edgeRelaxed(let relaxation) = $0 else { return nil }
                    return relaxation
                }
            }
            /// Selects edges that were not relaxed.
            public static var edgeNotRelaxed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeNotRelaxed(let value) = $0 else { return nil }
                    return value
                }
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

        /// A result from the Bellman-Ford algorithm.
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
            var labels = RelaxationLabels<Vertex, Weight>()
            var predecessors: [Vertex: Edge?] = [:]

            for vertex in graph.vertices() {
                observation?.receive(.vertexExamined(vertex))
                labels.costs[vertex] = .infinite
            }
            labels.costs[source] = .finite(.zero)

            let edges: [(Vertex, Edge, Vertex)]
            if graph.isUndirected {
                // A listed road has one representative. Each orientation can have its own cost.
                edges = graph.vertices().flatMap { from in
                    graph.outgoingEdges(of: from).compactMap { edge in
                        graph.destination(of: edge).map { (from, edge, $0) }
                    }
                }
            } else {
                edges = graph.edges().compactMap { edge in
                    guard let from = graph.source(of: edge), let to = graph.destination(of: edge) else { return nil }
                    return (from, edge, to)
                }
            }
            let cycle = graph.relaxDistances(
                &labels,
                along: edges,
                weight: { edge in
                    observation?.receive(.edgeExamined(edge))
                    return edgeWeight.costToExplore(edge, graph)
                },
                relaxed: { edge, destination, cost in
                    predecessors[destination] = edge
                    if case .finite(let value) = cost { observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: value))) }
                },
                unchanged: { observation?.receive(.edgeNotRelaxed($0)) },
                passCompleted: { observation?.receive(.relaxationIterationCompleted($0)) }
            )
            if let cycle { observation?.receive(.negativeCycleDetected(cycle)) }
            return Result(distances: labels.costs, predecessors: predecessors, hasNegativeCycle: cycle != nil)
        }

        @inlinable
        public func shortestPath(from source: Vertex, to destination: Vertex, observation: AlgorithmObservation<Event>? = nil) -> Path<Vertex, Edge>? {
            let result = shortestPathsFromSource(source, observation: observation)

            guard !result.hasNegativeCycle else {
                return nil
            }

            guard case .finite = result.distances[destination] else {
                return nil
            }

            var currentVertex = destination
            var pathVertices: [Vertex] = [destination]
            var pathEdges: [Edge] = []

            while let edge = result.predecessors[currentVertex] {
                guard let validEdge = edge else { break }
                pathEdges.append(validEdge)
                guard let predecessor = graph.source(of: validEdge) else { break }
                pathVertices.append(predecessor)
                currentVertex = predecessor
                if predecessor == source { break }
            }

            if pathVertices.last != source {
                pathVertices.append(source)
            }

            pathVertices.reverse()
            pathEdges.reverse()
            return Path(
                source: source,
                destination: destination,
                vertices: pathVertices,
                edges: pathEdges
            )
        }
    }

    extension BellmanFord: ShortestPathAlgorithm {
        @inlinable
        public func shortestPath(
            from source: Vertex,
            to destination: Vertex,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Vertex, Edge>? {
            BellmanFordShortestPath(weight: edgeWeight)
                .shortestPath(from: source, to: destination, in: graph, observation: observation)
        }
    }

    extension BellmanFord: AlgorithmObserving {}

    extension BellmanFord.Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent {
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
        public static func relaxation(from event: Self) -> BellmanFord.Relaxation? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }
#endif
