#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension BacktrackingDijkstra {

        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// A shortest path reported during backtracking.
        public struct FoundPath {
            /// The vertices in path order.
            public let vertices: [Vertex]
            /// The edges in path order.
            public let edges: [Edge]

            /// Creates a found-path payload.
            @inlinable
            init(vertices: [Vertex], edges: [Edge]) {
                self.vertices = vertices
                self.edges = edges
            }
        }

        /// An event emitted while backtracking Dijkstra runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex was examined.
            case vertexExamined(Vertex)
            /// An edge was examined.
            case edgeExamined(Edge)
            /// An edge was found to belong to a shortest path.
            case edgeFoundOnShortestPath(Edge)
            /// A vertex was finished.
            case vertexFinished(Vertex)
            /// A complete shortest path was found.
            case pathFound(FoundPath)
        }

        /// Selectors for backtracking Dijkstra events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .vertexExamined
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects edges found on shortest paths.
            public static var edgeFoundOnShortestPath: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeFoundOnShortestPath(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects finished vertices.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
            /// Selects found paths.
            public static var pathFound: AlgorithmEventCase<Event, FoundPath> {
                .init {
                    guard case .pathFound(let value) = $0 else { return nil }
                    return value
                }
            }
        }
    }

    extension BacktrackingDijkstra.FoundPath: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}
    extension BacktrackingDijkstra.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    /// One run of ``BacktrackingDijkstra`` over a graph.
    @usableFromInline
    struct BacktrackingDijkstraRun<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        @usableFromInline typealias Vertex = BacktrackingDijkstra<Graph, EdgeWeight>.Vertex
        @usableFromInline typealias Edge = BacktrackingDijkstra<Graph, EdgeWeight>.Edge
        @usableFromInline typealias FoundPath = BacktrackingDijkstra<Graph, EdgeWeight>.FoundPath
        @usableFromInline typealias Event = BacktrackingDijkstra<Graph, EdgeWeight>.Event
        @usableFromInline typealias Weight = BacktrackingDijkstra<Graph, EdgeWeight>.Weight

        /// The result of finding all shortest paths.
        @usableFromInline struct Result {
            /// The source vertex.
            @usableFromInline let source: Vertex
            /// The first minimum-cost matching destination, or the requested destination for a point-to-point query.
            @usableFromInline let destination: Vertex
            /// All paths with the minimum cost.
            @usableFromInline let paths: [GraphPath<Vertex, Edge>]
            /// The optimal cost (or nil if no path exists).
            @usableFromInline let optimalCost: Weight?

            /// Creates a new result.
            @inlinable
            init(source: Vertex, destination: Vertex, paths: [GraphPath<Vertex, Edge>], optimalCost: Weight?) {
                self.source = source
                self.destination = destination
                self.paths = paths
                self.optimalCost = optimalCost
            }
        }

        @usableFromInline
        let graph: Graph
        @usableFromInline
        var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>

        /// Creates a backtracking Dijkstra algorithm instance.
        ///
        /// - Parameters:
        ///   - graph: The graph to search
        ///   - edgeWeight: The cost definition for edge weights
        @inlinable
        init(
            on graph: Graph,
            edgeWeight: CostDefinition<Graph, EdgeWeight>
        ) {
            self.graph = graph
            self.configuration = .init(edgeWeight)
        }

        /// Finds all shortest paths from source until a condition is met.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - condition: A closure that determines when to stop searching
        ///   - observation: Optional algorithm observation
        /// - Returns: A result containing all paths with the minimum cost
        @inlinable
        func findAllShortestPaths(
            from source: Vertex,
            until condition: @escaping (Vertex) -> Bool,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Result {
            search(from: source, destination: nil, matching: condition, observation: observation)
        }

        /// Finds all shortest paths from source to destination.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - destination: The target vertex
        ///   - observation: Optional algorithm observation
        /// - Returns: A result containing all paths with the minimum cost
        @inlinable
        func findAllShortestPaths(
            from source: Vertex,
            to destination: Vertex,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Result {
            search(from: source, destination: destination, matching: { $0 == destination }, observation: observation)
        }

        /// Priority queue item for Dijkstra's algorithm.
        @usableFromInline struct PriorityItem {
            @usableFromInline let vertex: Vertex
            @usableFromInline let cost: Cost<Weight>

            @inlinable
            init(vertex: Vertex, cost: Cost<Weight>) {
                self.vertex = vertex
                self.cost = cost
            }
        }

        /// Keeps every optimal predecessor through the entire minimum-cost level. A zero-weight
        /// edge can contribute another path after its destination has already been settled.
        @inlinable
        func search(
            from source: Vertex,
            destination: Vertex?,
            matching condition: (Vertex) -> Bool,
            observation: AlgorithmObservation<Event>?
        ) -> Result {
            let incomplete = Result(source: source, destination: destination ?? source, paths: [], optimalCost: nil)
            guard let labels = collect(from: source, matching: condition, observation: observation) else { return incomplete }
            var paths: [GraphPath<Vertex, Edge>] = []
            for target in labels.goals {
                if graph.hasRunOut { break }
                for path in graph.predecessorPaths(from: source, to: target, predecessors: labels.predecessors) {
                    paths.append(path)
                    observation?.receive(.pathFound(.init(vertices: path.vertices, edges: path.edges)))
                }
            }
            // The final path observer or the goal's hash during the cost lookup can cancel.
            return graph.indexedValue(
                Result(
                    source: source,
                    destination: labels.goals.first ?? destination ?? source,
                    paths: paths,
                    optimalCost: labels.goals.first.flatMap { labels.costs[$0] }
                ),
                or: incomplete
            )
        }

        @inlinable
        func collect(
            from source: Vertex,
            rows: SearchRows<Graph>? = nil,
            matching condition: (Vertex) -> Bool,
            observation: AlgorithmObservation<Event>?
        ) -> OptimalPredecessors<Graph, Weight>? {
            guard configuration.expansions.remaining != 0 else { return nil }
            let cancellation = GraphCancellation(Graph.self)
            func run(_ edges: (Vertex) -> some Sequence<Graph.EdgeDescriptor>) -> OptimalPredecessors<Graph, Weight>? {
                var frontier = HeapFrontier<Vertex, Weight>()
                frontier.insert(source, at: .zero)
                var labels = OptimalPredecessors<Graph, Weight>(source: source)
                var optimalCost: Weight?
                var budget = configuration.expansions

                while let (vertex, cost) = frontier.next(in: labels.costs, cancellation: cancellation) {
                    if let optimalCost, cost > optimalCost { break }
                    // A partial level cannot certify that all equally good paths were found.
                    guard !cancellation.hasRunOut, budget.take() else { return nil }
                    observation?.receive(.vertexExamined(vertex))
                    guard !cancellation.hasRunOut else { return nil }
                    if condition(vertex) {
                        optimalCost = cost
                        labels.goals.append(vertex)
                    }
                    frontier.relax(
                        along: edges(vertex),
                        in: graph,
                        distances: &labels.costs,
                        cancellation: cancellation,
                        candidate: { edge, next in
                            observation?.receive(.edgeExamined(edge))
                            guard !cancellation.hasRunOut else { return nil }
                            guard let value = configuration.candidate(from: vertex, at: .finite(cost), via: edge, to: next, in: graph) else { return nil }
                            if let optimalCost, value > optimalCost { return nil }
                            return value
                        },
                        improved: { edge, next, _ in
                            labels.predecessors[next] = [edge]
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeFoundOnShortestPath(edge))
                        },
                        unchanged: { edge, next, tied in
                            guard tied else { return }
                            labels.predecessors[next, default: []].append(edge)
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeFoundOnShortestPath(edge))
                        }
                    )
                    guard !cancellation.hasRunOut else { return nil }
                    observation?.receive(.vertexFinished(vertex))
                }

                return cancellation.hasRunOut ? nil : labels
            }

            if let rows, SearchRows<Graph>.needsReplay {
                return run { rows.edges(of: $0, in: graph, cancellation: cancellation) }
            }
            return run { graph.outgoingEdges(of: $0) }
        }

    }

    extension BacktrackingDijkstraRun.PriorityItem: Equatable {
        @inlinable
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.cost == rhs.cost
        }
    }

    extension BacktrackingDijkstraRun.PriorityItem: Comparable {
        @inlinable
        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension BacktrackingDijkstra.Event: VertexExaminedEvent, VertexFinishedEvent, EdgeExaminedEvent {
        /// Returns a finished vertex carried by the event.
        @inlinable
        public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexFinished(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif
