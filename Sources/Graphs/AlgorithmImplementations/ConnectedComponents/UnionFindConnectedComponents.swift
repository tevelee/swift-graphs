#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import OrderedCollections

    /// Union-Find based connected components algorithm.
    ///
    /// This algorithm finds connected components using the Union-Find data structure.
    /// It processes edges to union vertices and then groups them by their root.
    ///
    /// - Complexity: O(V + E α(V)) where V is the number of vertices, E is the number of edges, and α is the inverse Ackermann function
    public struct UnionFindConnectedComponents<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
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

        /// Creates a new Union-Find connected components algorithm.
        ///
        /// - Parameter graph: The graph to find connected components in
        @inlinable
        public init(on graph: Graph) {
            self.graph = graph
        }

        /// Union every outgoing edge once. The result can feed either groups or caller-owned labels.
        @inlinable
        func componentSets(observation: AlgorithmObservation<Event>?) -> DisjointSets<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            var sets = DisjointSets(graph.vertices())

            // Registration preserves listing order, even for a computed view.
            for vertex in sets.vertices {
                if cancellation.hasRunOut { break }
                observation?.receive(.vertexDiscovered(vertex))

                if cancellation.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    if cancellation.hasRunOut { break }
                    observation?.receive(.edgeExamined(edge))

                    guard !cancellation.hasRunOut, let destination = graph.destination(of: edge) else { continue }
                    sets.union(vertex, destination)
                }
            }
            return sets
        }

        /// Finds connected components using Union-Find.
        ///
        /// - Parameter observation: An optional observation of the algorithm progress
        /// - Returns: The connected components result
        @inlinable
        public func connectedComponents(
            observation: AlgorithmObservation<Event>? = nil
        ) -> ConnectedComponentsResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            var sets = componentSets(observation: observation)
            // A partial scan can still show connected vertices as separate sets.
            guard !cancellation.hasRunOut else { return ConnectedComponentsResult(components: []) }
            let result = sets.groupedVertices()
            for component in result {
                if cancellation.hasRunOut { break }
                observation?.receive(.componentFinished(component))
            }

            return ConnectedComponentsResult(components: result)
        }
    }

    extension UnionFindConnectedComponents: ConnectedComponentsAlgorithm {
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
    extension UnionFindConnectedComponents.Event: VertexDiscoveredEvent, EdgeExaminedEvent {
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
