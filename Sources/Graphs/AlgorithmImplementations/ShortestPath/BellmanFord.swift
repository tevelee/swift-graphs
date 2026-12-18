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
            shortestPathsFromSource(source, listing: nil, observation: observation)
        }

        // Each row iterator owns its topology. Labels, weights and observations
        // still belong to the individual source search.
        @usableFromInline
        final class Listing {
            @usableFromInline let vertices: [Vertex]
            @usableFromInline var arcs: [(Vertex, Edge, Vertex)]?

            init(_ vertices: [Vertex]) { self.vertices = vertices }
        }

        @inlinable
        func shortestPathsFromSource(_ source: Vertex, listing: Listing?, observation: AlgorithmObservation<Event>?) -> Result {
            var labels = RelaxationLabels<Vertex, Weight>()
            var predecessors: [Vertex: Edge?] = [:]

            let undirected = listing?.arcs == nil && graph.isUndirected
            var sources: [Vertex] = []
            func initialize(_ vertex: Vertex) {
                if undirected { sources.append(vertex) }
                observation?.receive(.vertexExamined(vertex))
                labels.costs[vertex] = .infinite
            }
            let cancellation = GraphCancellation(Graph.self)
            if let listing {
                cancellation.forEach(listing.vertices, initialize)
            } else {
                cancellation.forEach(graph.vertices(), initialize)
            }
            let vertexCount = labels.costs.count
            labels.costs[source] = .finite(.zero)

            var edges: [(Vertex, Edge, Vertex)] = []
            if let arcs = listing?.arcs {
                edges = arcs
            } else {
                if undirected {
                    // A listed road has one representative. Each orientation can have its own cost.
                    cancellation.forEach(sources) { from in
                        cancellation.forEach(graph.outgoingEdges(of: from)) { edge in
                            if let to = graph.destination(of: edge) { edges.append((from, edge, to)) }
                        }
                    }
                } else {
                    cancellation.forEach(graph.edges()) { edge in
                        guard let from = graph.source(of: edge), !cancellation.hasRunOut, let to = graph.destination(of: edge) else { return }
                        edges.append((from, edge, to))
                    }
                }
                if !cancellation.hasRunOut { listing?.arcs = edges }
            }
            let cycle = labels.relax(
                cancellation: cancellation,
                vertexCount: vertexCount,
                along: edges,
                weight: { edgeWeight.costToExplore($0, graph) },
                examined: { observation?.receive(.edgeExamined($0)) },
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
            graph.shortestPath(from: source, to: destination, using: self, observation: observation)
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
            graph.shortestPath(from: source, to: destination, using: .bellmanFord(weight: edgeWeight), observation: observation)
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
