#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Closeness centrality algorithm implementation.
    ///
    /// Closeness centrality measures how close a vertex is to all other vertices in the graph.
    /// It's computed as the inverse of the sum of shortest path distances to all other vertices.
    /// Vertices with high closeness can reach all other vertices quickly.
    ///
    /// For disconnected graphs, vertices that cannot reach all other vertices have
    /// a closeness of 0.0.
    ///
    /// - Complexity: O(V × (V + E)) for unweighted graphs
    public struct ClosenessCentralityAlgorithm<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm where Graph.VertexDescriptor: Hashable {
        public typealias Event = ClosenessCentrality<Graph>.Event

        /// Creates a new closeness centrality algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func centrality(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let closeness = ClosenessCentrality(on: graph)
            return closeness.compute(observation: observation)
        }
    }

    /// Closeness centrality computation implementation.
    public struct ClosenessCentrality<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        /// An event emitted while closeness centrality is computed.
        public enum Event {
            /// A source vertex is about to be examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// A shortest-path distance was computed.
            case distanceComputed(source: Graph.VertexDescriptor, destination: Graph.VertexDescriptor, distance: Int)
        }

        /// Typed selectors for closeness-centrality events.
        public enum EventCases {
            /// Selects examined source vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexExamined(let vertex) = $0 else { return nil }
                    return vertex
                }
            }

            /// Selects computed distances.
            public static var distanceComputed: AlgorithmEventCase<Event, (source: Graph.VertexDescriptor, destination: Graph.VertexDescriptor, distance: Int)>
            {
                .init {
                    guard case .distanceComputed(let source, let destination, let distance) = $0 else { return nil }
                    return (source, destination, distance)
                }
            }
        }

        @usableFromInline
        let graph: Graph

        @inlinable
        public init(on graph: Graph) {
            self.graph = graph
        }

        @inlinable
        public func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
            let vertices = Array(graph.vertices())
            guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
            let count = vertices.count
            var closeness: [Graph.VertexDescriptor: Double] = [:]
            guard count > 1 else {
                if let vertex = vertices.first { closeness[vertex] = 0 }
                return CentralityResult(values: closeness)
            }
            var search = CentralitySearch(graph, vertices: vertices)
            for (i, source) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
                observation?.receive(.vertexExamined(source))
                var total = 0.0
                search.run(from: i) { vertex, distance in
                    total += Double(distance)
                    observation?.receive(.distanceComputed(source: source, destination: vertices[vertex], distance: distance))
                }
                guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
                closeness[source] = search.order.count == count - 1 ? closenessScore(count: count, total: total) : 0
            }
            return CentralityResult(values: closeness)
        }
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ClosenessCentrality.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }
#endif
