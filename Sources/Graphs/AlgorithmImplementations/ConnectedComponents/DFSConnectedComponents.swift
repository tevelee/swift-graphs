#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// DFS-based connected components algorithm.
    ///
    /// This algorithm finds connected components using depth-first search.
    /// Each component includes vertices joined by edges in either direction.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct DFSConnectedComponents<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        public enum Event {
            case vertexDiscovered(Vertex)
            case edgeExamined(Edge)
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
            public static var componentFinished: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .componentFinished(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The graph to find connected components in.
        @usableFromInline
        let graph: Graph

        /// Creates a new DFS connected components algorithm.
        ///
        /// - Parameter graph: The graph to find connected components in
        @inlinable
        public init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds connected components using DFS.
        ///
        /// - Parameter observation: An optional observation of the algorithm progress
        /// - Returns: The connected components result
        @inlinable
        public func connectedComponents(
            observation: AlgorithmObservation<Event>? = nil
        ) -> ConnectedComponentsResult<Vertex> {
            ConnectedComponentsResult(components: Array(componentIterator(observation: observation)))
        }

        @inlinable
        func componentIterator(observation: AlgorithmObservation<Event>?) -> AnyIterator<[Vertex]> {
            if graph.isUndirected {
                return componentIterator(in: WeakIncidenceGraph(graph), vertices: graph.vertices(), observation: observation)
            }
            // Indexing reverse incidences requires a full pass. Reuse its vertex order for roots.
            let vertices = Array(graph.vertices())
            return componentIterator(in: WeakIncidenceGraph(graph, directedVertices: vertices), vertices: vertices, observation: observation)
        }

        @inlinable
        func componentIterator(
            in weak: WeakIncidenceGraph<Graph>,
            vertices: some Sequence<Vertex>,
            observation: AlgorithmObservation<Event>?
        ) -> AnyIterator<[Vertex]> {
            var roots = vertices.makeIterator()
            var labels = SparsePropertyMap<Vertex, Int>()
            var pending: [Vertex] = []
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
                        neighbors: { vertex in
                            weak.outgoingEdges(of: vertex).lazy.map { incidence in
                                observation?.receive(.edgeExamined(incidence.edge))
                                return incidence.destination
                            }
                        },
                        visit: { vertex in
                            observation?.receive(.vertexDiscovered(vertex))
                            component.append(vertex)
                        }
                    )
                    guard !graph.hasRunOut else { return nil }
                    index += 1
                    observation?.receive(.componentFinished(component))
                    return component
                }
                return nil
            }
        }
    }

    extension DFSConnectedComponents: ConnectedComponentsAlgorithm {
        @inlinable
        public func connectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ConnectedComponentsResult<Graph.VertexDescriptor> {
            Self(on: graph).connectedComponents(observation: observation)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension DFSConnectedComponents.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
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
