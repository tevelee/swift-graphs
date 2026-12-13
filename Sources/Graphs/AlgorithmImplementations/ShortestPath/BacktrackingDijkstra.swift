#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Backtracking Dijkstra's algorithm for finding all shortest paths with the same minimum cost.
    ///
    /// This algorithm extends Dijkstra's algorithm to track all predecessors that lead to the
    /// optimal cost for each vertex, then backtracks to enumerate all paths with the minimum cost.
    ///
    /// Weights must be nonnegative. Only vertex-simple paths are returned, including when optimal edges form zero-weight cycles.
    /// The search costs O((V + E) log E). Enumeration explores simple predecessor branches and
    /// materializes each complete path in time proportional to its length.
    public struct BacktrackingDijkstra<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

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
            public init(vertices: [Vertex], edges: [Edge]) {
                self.vertices = vertices
                self.edges = edges
            }
        }

        /// An event emitted while backtracking Dijkstra runs.
        public enum Event {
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
            /// Selects edges found on shortest paths.
            public static var edgeFoundOnShortestPath: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeFoundOnShortestPath(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects finished vertices.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexFinished(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects found paths.
            public static var pathFound: AlgorithmEventCase<Event, FoundPath> {
                .init {
                    guard case .pathFound(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The result of finding all shortest paths.
        public struct Result {
            /// The source vertex.
            public let source: Vertex
            /// The first minimum-cost matching destination, or the requested destination for a point-to-point query.
            public let destination: Vertex
            /// All paths with the minimum cost.
            public let paths: [Path<Vertex, Edge>]
            /// The optimal cost (or nil if no path exists).
            public let optimalCost: Weight?

            /// Creates a new result.
            @inlinable
            public init(source: Vertex, destination: Vertex, paths: [Path<Vertex, Edge>], optimalCost: Weight?) {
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
        public init(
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
        public func findAllShortestPaths(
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
        public func findAllShortestPaths(
            from source: Vertex,
            to destination: Vertex,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Result {
            search(from: source, destination: destination, matching: { $0 == destination }, observation: observation)
        }

        /// Priority queue item for Dijkstra's algorithm.
        public struct PriorityItem {
            public let vertex: Vertex
            public let cost: Cost<Weight>

            @inlinable
            public init(vertex: Vertex, cost: Cost<Weight>) {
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
            var frontier = HeapFrontier<Vertex, Weight>()
            frontier.insert(source, at: .zero)
            var costs = SparsePropertyMap<Vertex, Weight>()
            costs[source] = .zero
            var predecessors: [Vertex: [(vertex: Vertex, edge: Edge)]] = [:]
            var destinations: [Vertex] = []
            var optimalCost: Weight?
            var budget = configuration.expansions

            while !graph.hasRunOut, let (vertex, cost) = frontier.next(in: costs) {
                if let optimalCost, cost > optimalCost { break }
                // A partial level cannot certify that all equally good paths were found.
                guard budget.take() else {
                    return Result(source: source, destination: destination ?? source, paths: [], optimalCost: nil)
                }
                observation?.receive(.vertexExamined(vertex))
                if condition(vertex) {
                    optimalCost = cost
                    destinations.append(vertex)
                    if destination != nil {
                        observation?.receive(.vertexFinished(vertex))
                        continue
                    }
                }
                frontier.relax(
                    from: vertex,
                    in: graph,
                    distances: &costs,
                    candidate: { edge, next in
                        observation?.receive(.edgeExamined(edge))
                        guard let value = configuration.candidate(from: vertex, at: .finite(cost), via: edge, to: next, in: graph) else { return nil }
                        if let optimalCost, value > optimalCost { return nil }
                        return value
                    },
                    improved: { edge, next, _ in
                        predecessors[next] = [(vertex, edge)]
                        observation?.receive(.edgeFoundOnShortestPath(edge))
                    },
                    unchanged: { edge, next, tied in
                        guard tied else { return }
                        predecessors[next, default: []].append((vertex, edge))
                        observation?.receive(.edgeFoundOnShortestPath(edge))
                    }
                )
                observation?.receive(.vertexFinished(vertex))
            }

            var paths: [Path<Vertex, Edge>] = []
            for target in destinations {
                if graph.hasRunOut { break }
                enumeratePaths(from: source, to: target, predecessors: predecessors) { path in
                    paths.append(path)
                    observation?.receive(.pathFound(.init(vertices: path.vertices, edges: path.edges)))
                }
            }
            return Result(source: source, destination: destinations.first ?? destination ?? source, paths: paths, optimalCost: optimalCost)
        }

        /// Walks the predecessor branches with one mutable path. Keeping membership on the
        /// current branch permits distinct paths through a zero-weight cycle without revisiting a vertex.
        @inlinable
        func enumeratePaths(
            from source: Vertex,
            to target: Vertex,
            predecessors: [Vertex: [(vertex: Vertex, edge: Edge)]],
            emit: (Path<Vertex, Edge>) -> Void
        ) {
            var arrivals: [(vertex: Vertex, edge: Edge)] = []
            var active: Set<Vertex> = [target]
            var stack = [(vertex: target, incoming: (predecessors[target] ?? []).makeIterator())]
            while !stack.isEmpty, !graph.hasRunOut {
                let index = stack.count - 1
                let vertex = stack[index].vertex
                if vertex == source {
                    emit(Path(from: source, following: arrivals.reversed()))
                } else if let predecessor = stack[index].incoming.next() {
                    if active.insert(predecessor.vertex).inserted {
                        arrivals.append((vertex, predecessor.edge))
                        stack.append((predecessor.vertex, (predecessors[predecessor.vertex] ?? []).makeIterator()))
                    }
                    continue
                }
                stack.removeLast()
                active.remove(vertex)
                _ = arrivals.popLast()
            }
        }
    }

    extension BacktrackingDijkstra.PriorityItem: Equatable {
        @inlinable
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.cost == rhs.cost
        }
    }

    extension BacktrackingDijkstra.PriorityItem: Comparable {
        @inlinable
        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }

    extension BacktrackingDijkstra: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension BacktrackingDijkstra.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
