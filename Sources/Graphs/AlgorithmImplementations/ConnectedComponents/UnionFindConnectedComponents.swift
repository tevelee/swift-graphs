#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension UnionFindConnectedComponents {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while union-find groups connected components.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex is about to supply its outgoing edges.
            case vertexDiscovered(Vertex)
            /// An outgoing edge is about to join the components of its endpoints.
            case edgeExamined(Edge)
            /// A component is complete. Components are sent together, after every edge has been read.
            case componentFinished([Vertex])
        }

        /// Selects one kind of event, as in `.observing(.vertexDiscovered)`.
        public enum EventCases {
            /// Selects vertices as their outgoing edges are read.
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

    extension UnionFindConnectedComponents.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

    extension DisjointSets {
        /// Join every outgoing edge once for either groups or caller-owned labels.
        @inlinable
        mutating func joinEdges<G: IncidenceGraph>(
            in graph: G,
            discover: (Vertex) -> Void = { _ in },
            examine: (G.EdgeDescriptor) -> Void = { _ in }
        ) where G.VertexDescriptor == Vertex {
            let cancellation = GraphCancellation(G.self)

            // Registration preserves listing order, even for a computed view.
            for (source, vertex) in vertices.enumerated() {
                if cancellation.hasRunOut { break }
                discover(vertex)

                if cancellation.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    if cancellation.hasRunOut { break }
                    examine(edge)

                    guard !cancellation.hasRunOut else { break }
                    guard let destination = graph.destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { break }
                    if let target = indices[destination] { forest.join(source, target) }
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

        /// Finds connected components using Union-Find.
        ///
        /// - Parameter observation: An optional observation of the algorithm progress
        /// - Returns: The connected components result
        @inlinable
        func connectedComponents(
            observation: AlgorithmObservation<Event>? = nil
        ) -> ConnectedComponentsResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            var sets = DisjointSets(graph.vertices())
            sets.joinEdges(
                in: graph,
                discover: { observation?.receive(.vertexDiscovered($0)) },
                examine: { observation?.receive(.edgeExamined($0)) }
            )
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
    extension UnionFindConnectedComponents.Event: VertexDiscoveredEvent, EdgeExaminedEvent, ComponentFinishedEvent {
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
