#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// DFS-based algorithm for topological sorting.
    ///
    /// This algorithm uses depth-first search and processes vertices in reverse finish time order.
    /// If a back edge is detected during DFS, the graph contains a cycle.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct DFSTopologicalSort<Graph: IncidenceGraph & VertexListGraph>: TopologicalSortAlgorithm where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        public enum Event {
            case vertexDiscovered(Vertex)
            case edgeExamined(Edge)
            case treeEdgeTraversed(Edge)
            case backEdgeDetected(Edge)
            case forwardEdgeTraversed(Edge)
            case crossEdgeTraversed(Edge)
            case vertexFinished(Vertex)
            case cycleDetected([Vertex])
        }

        public enum EventCases {
            public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexDiscovered(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var treeEdgeTraversed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .treeEdgeTraversed(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var backEdgeDetected: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .backEdgeDetected(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var forwardEdgeTraversed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .forwardEdgeTraversed(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var crossEdgeTraversed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .crossEdgeTraversed(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexFinished(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var cycleDetected: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cycleDetected(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// Creates a new DFS topological sort algorithm.
        @inlinable
        public init() {}

        /// Performs topological sort using DFS.
        ///
        /// - Parameters:
        ///   - graph: The graph to sort topologically.
        ///   - observation: An optional observation of the algorithm progress.
        /// - Returns: The topological sort result.
        @inlinable
        public func topologicalSort(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> TopologicalSortResult<Graph.VertexDescriptor> {
            let tracking = observation.map { downstream in
                AlgorithmObservation<DepthFirstSearch<Graph>.Event> { event in
                    switch event {
                        case .vertexDiscovered(let vertex): downstream.receive(.vertexDiscovered(vertex))
                        case .edgeExamined(let edge): downstream.receive(.edgeExamined(edge))
                        case .treeEdgeTraversed(let edge): downstream.receive(.treeEdgeTraversed(edge))
                        case .backEdgeTraversed(let edge): downstream.receive(.backEdgeDetected(edge))
                        case .forwardEdgeTraversed(let edge): downstream.receive(.forwardEdgeTraversed(edge))
                        case .crossEdgeTraversed(let edge): downstream.receive(.crossEdgeTraversed(edge))
                        case .vertexFinished(let vertex): downstream.receive(.vertexFinished(vertex))
                        case .vertexExamined: break
                    }
                }
            }

            var cycle: [Vertex] = []
            var order = graph.depthFirstFinishOrder(observation: tracking) { destination, path in
                guard cycle.isEmpty, let start = path.lastIndex(where: { $0.vertex == destination }) else { return }
                cycle = path[start...].map(\.vertex)
            }
            if !cycle.isEmpty { observation?.receive(.cycleDetected(cycle)) }
            order.reverse()
            return TopologicalSortResult(sortedVertices: order, hasCycle: !cycle.isEmpty, cycleVertices: cycle)
        }
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension DFSTopologicalSort.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
        @inlinable
        public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexDiscovered(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif
