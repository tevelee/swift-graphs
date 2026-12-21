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
                .vertexDiscovered
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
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
