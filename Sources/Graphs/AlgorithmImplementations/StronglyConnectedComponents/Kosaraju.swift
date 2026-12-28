#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import OrderedCollections

    extension Kosaraju {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while Kosaraju’s algorithm runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A pass reached a vertex for the first time. Each of the two passes sends this once per vertex.
            case vertexDiscovered(Vertex)
            /// An edge is about to be followed or skipped. The first pass follows edges forward, the second backward.
            case edgeExamined(Edge)
            /// A pass has examined every edge of a vertex.
            case vertexFinished(Vertex)
            /// The second pass is about to collect the component of this vertex.
            case componentStarted(Vertex)
            /// Every vertex of a component has been found.
            case componentFinished([Vertex])
        }

        /// Selects one kind of event, as in `.observing(.vertexDiscovered)`.
        public enum EventCases {
            /// Selects vertices as each pass discovers them.
            public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
                .vertexDiscovered
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects vertices as each pass leaves them.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
            /// Selects the first vertex of each component.
            public static var componentStarted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .componentStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects complete components.
            public static var componentFinished: AlgorithmEventCase<Event, [Vertex]> {
                .componentFinished
            }
        }
    }

    extension Kosaraju.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    /// One run of ``Kosaraju`` over a graph.
    @usableFromInline
    struct KosarajuRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Vertex = Kosaraju<Graph>.Vertex
        @usableFromInline typealias Edge = Kosaraju<Graph>.Edge
        @usableFromInline typealias Event = Kosaraju<Graph>.Event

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

        // A transpose can read the very producers consumed by the first
        // pass. Keep independent and repeatable rows on the direct path.
        @inlinable
        var sharesInput: Bool {
            needsIncidenceCapture(Graph.self)
                || (Graph.self is any ReversibleIncidenceRows.Type && !(Graph.self is any RepeatableIncidenceRows.Type))
        }

        @inlinable
        func stronglyConnectedComponents(observation: AlgorithmObservation<Event>?) -> StronglyConnectedComponentsResult<Vertex> {
            if sharesInput { return components(in: graph.memoized(), observation: observation) }
            return components(in: graph, observation: observation)
        }

        // Keep the original event type when running on retained or recording rows.
        @inlinable
        func components<Rows: IncidenceGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Vertex> where Rows.VertexDescriptor == Vertex, Rows.EdgeDescriptor == Edge {
            let pass = Pass(graph: graph, observation: observation)
            // Open the conditional conformance once, before reading any rows.
            func open<Native: NativeKosarajuPass>(_ native: Native) -> (() -> StronglyConnectedComponentsResult<Vertex>)? {
                native.run as? () -> StronglyConnectedComponentsResult<Vertex>
            }
            if let native = pass as? any NativeKosarajuPass, let run = open(native) {
                return run()
            }
            var incoming: [Vertex: [Edge]] = [:]
            let order = graph.depthFirstFinishOrder(
                observation: pass.observer(for: Rows.self),
                onDestination: { edge, destination in incoming[destination, default: []].append(edge) }
            )
            return pass.collect(order, in: IncomingEdgeIndex(base: graph, incoming: incoming).reversed())
        }

        @usableFromInline
        struct Pass<Rows: IncidenceGraph & VertexListGraph> where Rows.VertexDescriptor == Vertex, Rows.EdgeDescriptor == Edge {
            @usableFromInline let graph: Rows
            @usableFromInline let observation: AlgorithmObservation<Event>?

            @inlinable
            init(graph: Rows, observation: AlgorithmObservation<Event>?) {
                self.graph = graph
                self.observation = observation
            }

            @inlinable
            func observer<Traversal: IncidenceGraph>(for _: Traversal.Type) -> AlgorithmObservation<DepthFirstSearch<Traversal>.Event>?
            where Traversal.VertexDescriptor == Vertex, Traversal.EdgeDescriptor == Edge {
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

            @inlinable
            func collect<Transpose: IncidenceGraph>(_ finishOrder: [Vertex], in transpose: Transpose) -> StronglyConnectedComponentsResult<Vertex>
            where Transpose.VertexDescriptor == Vertex, Transpose.EdgeDescriptor == Edge {
                var secondPass = DepthFirstSearchVisits<Transpose>.Forest(graph: transpose, observation: observer(for: Transpose.self))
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
    }

    @usableFromInline
    protocol NativeKosarajuPass {
        associatedtype Output
        func run() -> Output
    }

    extension KosarajuRun.Pass: NativeKosarajuPass where Rows: BidirectionalGraph {
        @inlinable
        func run() -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> {
            let order = graph.depthFirstFinishOrder(observation: observer(for: Rows.self))
            return collect(order, in: graph.reversed())
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension Kosaraju.Event: VertexDiscoveredEvent, VertexFinishedEvent, EdgeExaminedEvent, ComponentFinishedEvent {
        /// Returns the vertices of a completed component.
        @inlinable
        public static func finishedComponent(from event: Self) -> [Graph.VertexDescriptor]? {
            guard case .componentFinished(let vertices) = event else { return nil }
            return vertices
        }

        /// Returns a finished vertex carried by the event.
        @inlinable
        public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexFinished(let vertex) = event else { return nil }
            return vertex
        }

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
