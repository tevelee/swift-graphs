#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension DepthFirstConnectedComponents {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while the depth-first search for connected components runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex joined the current component.
            case vertexDiscovered(Vertex)
            /// An edge was read from one of its endpoints. Both endpoints read it, whatever its direction.
            case edgeExamined(Edge)
            /// Every vertex of a component has been found.
            case componentFinished([Vertex])
        }

        /// Selects one kind of event, as in `.observing(.vertexDiscovered)`.
        public enum EventCases {
            /// Selects vertices as they join a component.
            public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
                .vertexDiscovered
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects complete components.
            public static var componentFinished: AlgorithmEventCase<Event, [Vertex]> {
                .componentFinished
            }
        }
    }

    extension DepthFirstConnectedComponents.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    /// One run of ``DepthFirstConnectedComponents`` over a graph.
    @usableFromInline
    struct DepthFirstConnectedComponentsRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Vertex = DepthFirstConnectedComponents<Graph>.Vertex
        @usableFromInline typealias Edge = DepthFirstConnectedComponents<Graph>.Edge
        @usableFromInline typealias Event = DepthFirstConnectedComponents<Graph>.Event

        /// The graph to find connected components in.
        @usableFromInline
        let graph: Graph

        /// Creates a new DFS connected components algorithm.
        ///
        /// - Parameter graph: The graph to find connected components in
        @inlinable
        init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds connected components using DFS.
        ///
        /// - Parameter observation: An optional observation of the algorithm progress
        /// - Returns: The connected components result
        @inlinable
        func connectedComponents(
            observation: AlgorithmObservation<Event>? = nil
        ) -> ConnectedComponentsResult<Vertex> {
            let components = Array(componentIterator(observation: observation))
            return ConnectedComponentsResult(components: components, cancellation: GraphCancellation(Graph.self))
        }

        @inlinable
        func componentIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<[Vertex]> {
            if graph.isUndirected {
                return componentIterator(
                    in: SymmetricIncidences(graph),
                    vertices: graph.vertices(),
                    vertex: { $0 },
                    edge: { $0 },
                    observation: observation
                )
            }
            guard let index = WeakIncidenceIndex(graph, symmetric: false, retainingEdges: observation != nil) else { return AnyIterator { nil } }
            return componentIterator(
                in: index,
                vertices: index.members.indices,
                vertex: { index.members[$0] },
                edge: index.originalEdge,
                observation: observation
            )
        }

        @inlinable
        func componentIterator<Weak: IncidenceGraph, Key: Hashable, Label>(
            in weak: Weak,
            vertices: some Sequence<Key>,
            vertex: @escaping (Key) -> Vertex,
            edge: @escaping (Label) -> Edge,
            observation: AlgorithmObservation<Event>?
        ) -> AnyIterator<[Vertex]> where Weak.VertexDescriptor == Key, Weak.EdgeDescriptor == (source: Key, destination: Key, edge: Label) {
            var roots = vertices.makeIterator()
            var labels = SparsePropertyMap<Key, Int>()
            var pending: [Key] = []
            var index = 0
            return AnyIterator {
                while !graph.hasRunOut, let root = roots.next() {
                    guard labels[root] == nil else { continue }
                    var component: [Vertex] = []
                    graph.visitWeakComponent(
                        from: root,
                        index: index,
                        storingIn: &labels,
                        pending: &pending,
                        neighbors: { key in
                            weak.outgoingEdges(of: key).lazy.map { incidence in
                                // Resolving an undirected incidence can cancel inside destination(of:).
                                if let observation, !graph.hasRunOut { observation.receive(.edgeExamined(edge(incidence.edge))) }
                                return incidence.destination
                            }
                        },
                        visit: { key in
                            let vertex = vertex(key)
                            observation?.receive(.vertexDiscovered(vertex))
                            component.append(vertex)
                        }
                    )
                    guard !graph.hasRunOut else { return nil }
                    index += 1
                    observation?.receive(.componentFinished(component))
                    return graph.hasRunOut ? nil : component
                }
                return nil
            }
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension DepthFirstConnectedComponents.Event: VertexDiscoveredEvent, EdgeExaminedEvent, ComponentFinishedEvent {
        /// Returns the vertices of a completed component.
        @inlinable
        public static func finishedComponent(from event: Self) -> [Graph.VertexDescriptor]? {
            guard case .componentFinished(let vertices) = event else { return nil }
            return vertices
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
