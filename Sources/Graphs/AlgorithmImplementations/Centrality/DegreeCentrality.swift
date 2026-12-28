#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Degree centrality algorithm implementation.
    ///
    /// Degree centrality measures the number of connections a vertex has.
    /// It's the simplest centrality measure, counting the out-degree of each vertex.
    ///
    /// For undirected graphs represented as directed graphs (with edges in both directions),
    /// degree centrality counts outgoing edges. For proper normalization, consider using
    /// total degree (in-degree + out-degree) with a `BidirectionalGraph`.
    ///
    /// - Complexity: O(V + E)
    public struct DegreeCentrality<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        /// Whether to normalize by maximum possible degree.
        ///
        /// When normalized, values are divided by the maximum degree in the graph,
        /// making them comparable across graphs of different sizes.
        public let normalized: Bool

        /// Counts outgoing edges without scaling the scores.
        @inlinable
        public func unnormalized() -> Self { .init(normalized: false) }

        /// Creates a new degree centrality algorithm.
        ///
        /// - Parameter normalized: Whether to normalize values (default: true)
        @inlinable
        public init(normalized: Bool = true) {
            self.normalized = normalized
        }

        @inlinable
        public func centrality(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let degree = DegreeCentralityRun(on: graph, normalized: normalized)
            return degree.compute(observation: observation)
        }
    }

    extension DegreeCentrality {
        /// An event emitted while degree centrality is computed.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex is about to be examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// The degree of a vertex was computed.
            case degreeComputed(vertex: Graph.VertexDescriptor, degree: Int)
        }

        /// Typed selectors for degree-centrality events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .vertexExamined
            }

            /// Selects computed vertex degrees.
            public static var degreeComputed: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, degree: Int)> {
                .init {
                    guard case .degreeComputed(let vertex, let degree) = $0 else { return nil }
                    return (vertex, degree)
                }
            }
        }
    }

    extension DegreeCentrality.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    /// One run of ``DegreeCentrality`` over a graph.
    @usableFromInline
    struct DegreeCentralityRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Event = DegreeCentrality<Graph>.Event

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let normalized: Bool

        @inlinable
        init(on graph: Graph, normalized: Bool) {
            self.graph = graph
            self.normalized = normalized
        }

        @inlinable
        func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .incomplete }
            var degree: [Graph.VertexDescriptor: Double] = [:]
            var vertices: [Graph.VertexDescriptor] = []
            var maxDegree = 0

            for vertex in graph.vertices() {
                guard !cancellation.hasRunOut else { return .incomplete }
                guard degree[vertex] == nil else { continue }
                guard !cancellation.hasRunOut else { return .incomplete }
                observation?.receive(.vertexExamined(vertex))
                guard !cancellation.hasRunOut else { return .incomplete }
                let deg = graph.outDegree(of: vertex)
                guard !cancellation.hasRunOut else { return .incomplete }
                degree[vertex] = Double(deg)
                guard !cancellation.hasRunOut else { return .incomplete }
                vertices.append(vertex)
                maxDegree = max(maxDegree, deg)
                observation?.receive(.degreeComputed(vertex: vertex, degree: deg))
            }

            guard !cancellation.hasRunOut else { return .incomplete }
            if normalized && maxDegree > 0 {
                let maximum = Double(maxDegree)
                return CentralityResult(values: degree.mapValues { $0 / maximum }, vertices: vertices)
            }
            return CentralityResult(values: degree, vertices: vertices)
        }
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension DegreeCentrality.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }
#endif
