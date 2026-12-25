#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension UnionFindConnectedComponents {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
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
    }

    /// One run of ``UnionFindConnectedComponents`` over a graph.
    @usableFromInline
    struct UnionFindConnectedComponentsRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Vertex = UnionFindConnectedComponents<Graph>.Vertex
        @usableFromInline typealias Edge = UnionFindConnectedComponents<Graph>.Edge
        @usableFromInline typealias Event = UnionFindConnectedComponents<Graph>.Event

        /// The graph to find connected components in.
        @usableFromInline
        let graph: Graph

        /// Creates a new Union-Find connected components algorithm.
        ///
        /// - Parameter graph: The graph to find connected components in
        @inlinable
        init(on graph: Graph) {
            self.graph = graph
        }

        /// Union every outgoing edge once. The result can feed either groups or caller-owned labels.
        @inlinable
        func componentSets(observation: AlgorithmObservation<Event>?) -> DisjointSets<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            var sets = DisjointSets(graph.vertices())

            // Registration preserves listing order, even for a computed view.
            for (source, vertex) in sets.vertices.enumerated() {
                if cancellation.hasRunOut { break }
                observation?.receive(.vertexDiscovered(vertex))

                if cancellation.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    if cancellation.hasRunOut { break }
                    observation?.receive(.edgeExamined(edge))

                    guard !cancellation.hasRunOut else { break }
                    guard let destination = graph.destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { break }
                    if let target = sets.indices[destination] { sets.forest.join(source, target) }
                }
            }
            return sets
        }

        /// Finds connected components using Union-Find.
        ///
        /// - Parameter observation: An optional observation of the algorithm progress
        /// - Returns: The connected components result
        @inlinable
        func connectedComponents(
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

            return ConnectedComponentsResult(components: result, cancellation: cancellation)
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
