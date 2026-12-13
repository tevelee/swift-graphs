#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import DequeModule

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
            let count = graph.vertexCount
            var closeness: [Graph.VertexDescriptor: Double] = [:]
            for source in graph.vertices() {
                if graph.hasRunOut { break }
                guard count > 1 else {
                    closeness[source] = 0
                    continue
                }
                observation?.receive(.vertexExamined(source))
                var seen: Set<Graph.VertexDescriptor> = [source]
                var queue: Deque<(Graph.VertexDescriptor, Int)> = [(source, 0)]
                var total = 0.0
                while let (vertex, depth) = queue.popFirst() {
                    for edge in graph.outgoingEdges(of: vertex) {
                        guard let next = graph.destination(of: edge), seen.insert(next).inserted else { continue }
                        let distance = depth + 1
                        total += Double(distance)
                        queue.append((next, distance))
                        observation?.receive(.distanceComputed(source: source, destination: next, distance: distance))
                    }
                }
                // A source has positive closeness only if it can reach every other vertex.
                closeness[source] = seen.count == count ? Double(count - 1) / total : 0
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
