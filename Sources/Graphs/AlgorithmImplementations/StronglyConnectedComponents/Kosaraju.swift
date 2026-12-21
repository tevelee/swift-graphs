#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import OrderedCollections

    extension KosarajuStronglyConnectedComponentsAlgorithm {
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
                .vertexDiscovered
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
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
    }

    /// One run of ``KosarajuStronglyConnectedComponentsAlgorithm`` over a graph.
    @usableFromInline
    struct KosarajuRun<Graph: BidirectionalGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Vertex = KosarajuStronglyConnectedComponentsAlgorithm<Graph>.Vertex
        @usableFromInline typealias Edge = KosarajuStronglyConnectedComponentsAlgorithm<Graph>.Edge
        @usableFromInline typealias Event = KosarajuStronglyConnectedComponentsAlgorithm<Graph>.Event

        /// The graph to find strongly connected components in.
        @usableFromInline
        let graph: Graph

        /// Creates a new Kosaraju algorithm instance.
        ///
        /// - Parameter graph: The graph to find strongly connected components in.
        @inlinable
        init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds strongly connected components in the graph.
        ///
        /// - Parameter observation: An optional observation of the algorithm's progress.
        /// - Returns: The strongly connected components result.
        @inlinable
        func stronglyConnectedComponents(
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

            let finishOrder = graph.depthFirstFinishOrder(observation: passObservation(for: Graph.self))

            let transpose = graph.reversed()
            var secondPass = DepthFirstSearch<ReversedGraphView<Graph>>.Forest(
                graph: transpose,
                observation: passObservation(for: ReversedGraphView<Graph>.self)
            )
            secondPass.reserveVisitCapacity(finishOrder.count)
            var components: [[Vertex]] = []
            for root in finishOrder.reversed() {
                guard !secondPass.cancellation.hasRunOut else { break }
                guard secondPass.startTree(at: root) else { continue }
                observation?.receive(.componentStarted(root))
                var component: [Vertex] = []
                while let step = secondPass.advance(allowing: { _, _, _ in true }) {
                    if case .discovered(let vertex, _, _) = step { component.append(vertex) }
                }
                guard !secondPass.cancellation.hasRunOut else { break }
                components.append(component)
                observation?.receive(.componentFinished(component))
            }

            return StronglyConnectedComponentsResult(components: components, cancellation: secondPass.cancellation)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension KosarajuStronglyConnectedComponentsAlgorithm.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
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
