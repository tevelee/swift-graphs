#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import OrderedCollections

    /// Kosaraju's algorithm for finding strongly connected components.
    ///
    /// Kosaraju's algorithm finds strongly connected components in a directed graph
    /// by performing two depth-first searches: first on the original graph to get
    /// finish times, then on the transposed graph in reverse finish time order.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct Kosaraju<Graph: BidirectionalGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        public enum Event {
            case vertexDiscovered(Vertex)
            case edgeExamined(Edge)
            case vertexFinished(Vertex)
            case componentStarted(Vertex)
            case componentFinished([Vertex])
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
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexFinished(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var componentStarted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .componentStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var componentFinished: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .componentFinished(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The graph to find strongly connected components in.
        @usableFromInline
        let graph: Graph

        /// Creates a new Kosaraju algorithm instance.
        ///
        /// - Parameter graph: The graph to find strongly connected components in.
        @inlinable
        public init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds strongly connected components in the graph.
        ///
        /// - Parameter observation: An optional observation of the algorithm's progress.
        /// - Returns: The strongly connected components result.
        @inlinable
        public func stronglyConnectedComponents(
            observation: AlgorithmObservation<Event>? = nil
        ) -> StronglyConnectedComponentsResult<Vertex> {
            func passObservation<Pass: IncidenceGraph>(for _: Pass.Type) -> AlgorithmObservation<DepthFirstSearch<Pass>.Event>?
            where Pass.VertexDescriptor == Vertex, Pass.EdgeDescriptor == Edge {
                observation.map { downstream in
                    .init { event in
                        switch event {
                            case .vertexDiscovered(let vertex): downstream.receive(.vertexDiscovered(vertex))
                            case .edgeExamined(let edge): downstream.receive(.edgeExamined(edge))
                            case .vertexFinished(let vertex): downstream.receive(.vertexFinished(vertex))
                            default: break
                        }
                    }
                }
            }

            var finishOrder: [Vertex] = []
            finishOrder.reserveCapacity(graph.vertexCount)
            var firstPass = DepthFirstSearch<Graph>.Forest(graph: graph, observation: passObservation(for: Graph.self))
            for root in graph.vertices() where firstPass.startTree(at: root) {
                while let step = firstPass.advance(allowing: { _, _, _ in true }) {
                    if case .finished(let vertex) = step { finishOrder.append(vertex) }
                }
            }

            let transpose = graph.transpose()
            var secondPass = DepthFirstSearch<ReversedGraphView<Graph>>.Forest(
                graph: transpose,
                observation: passObservation(for: ReversedGraphView<Graph>.self)
            )
            var components: [[Vertex]] = []
            for root in finishOrder.reversed() where secondPass.startTree(at: root) {
                observation?.receive(.componentStarted(root))
                var component: [Vertex] = []
                while let step = secondPass.advance(allowing: { _, _, _ in true }) {
                    if case .discovered(let vertex, _, _) = step { component.append(vertex) }
                }
                components.append(component)
                observation?.receive(.componentFinished(component))
            }

            return StronglyConnectedComponentsResult(components: components)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension Kosaraju.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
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
