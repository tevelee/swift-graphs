#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Scores each vertex by the reciprocal of its mean hop count to the other vertices.
    ///
    /// Follow outgoing edges. If a vertex reaches all other vertices, divide their
    /// count by the sum of the shortest hop counts. For example, on the path
    /// `0 → 1 → 2`, vertex 0 scores `2 / (1 + 2)`. Vertices 1 and 2 score zero
    /// because neither can reach vertex 0. A lone vertex also scores zero.
    ///
    /// - Complexity: O(V × (V + E)) time and O(V + E) auxiliary space.
    ///   The searches share one copy of the outgoing neighbor lists.
    public struct ClosenessCentrality<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        /// Creates a new closeness centrality algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func centrality(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let closeness = ClosenessCentralityRun(on: graph)
            return closeness.compute(observation: observation)
        }
    }

    extension ClosenessCentrality {
        /// An event emitted while closeness centrality is computed.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A source vertex is about to be examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// A shortest-path distance was computed.
            case distanceComputed(source: Graph.VertexDescriptor, destination: Graph.VertexDescriptor, distance: Int)
        }

        /// Typed selectors for closeness-centrality events.
        public enum EventCases {
            /// Selects examined source vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .vertexExamined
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
    }

    extension ClosenessCentrality.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    extension CentralityRows {
        // A vertex without incoming edges is reachable only from itself. With
        // two such vertices no source can reach the entire graph.
        @usableFromInline
        func zeroCloseness(count: Int, cancellation: GraphCancellation) -> [Bool] {
            var hasIncoming = Array(repeating: false, count: count)
            for target in neighbors {
                if cancellation.hasRunOut { break }
                hasIncoming[target] = true
            }
            guard let root = hasIncoming.firstIndex(of: false) else { return Array(repeating: false, count: count) }
            var excluded = Array(repeating: true, count: count)
            if root == hasIncoming.lastIndex(of: false) { excluded[root] = false }
            return excluded
        }
    }

    /// One run of ``ClosenessCentrality`` over a graph.
    @usableFromInline
    struct ClosenessCentralityRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Event = ClosenessCentrality<Graph>.Event

        @usableFromInline
        let graph: Graph

        @inlinable
        init(on graph: Graph) {
            self.graph = graph
        }

        @inlinable
        func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .incomplete }
            let index = graph.vertexIndex()
            let vertices = index.descriptors
            guard !cancellation.hasRunOut else { return .incomplete }
            let count = vertices.count
            var closeness = [Graph.VertexDescriptor: Double](minimumCapacity: count)
            guard count > 1 else {
                if let vertex = vertices.first { closeness[vertex] = 0 }
                guard !cancellation.hasRunOut else { return .incomplete }
                return CentralityResult(values: closeness, vertices: vertices)
            }
            var search = CentralitySearch(graph, index: index)
            // Observers still receive each source's complete sequence of distances.
            var knownZero = observation == nil ? search.rows.zeroCloseness(count: count, cancellation: cancellation) : nil
            for (i, source) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return .incomplete }
                if knownZero?[i] == true {
                    closeness[source] = 0
                    continue
                }
                observation?.receive(.vertexExamined(source))
                var total = 0.0
                search.run(from: i) { vertex, distance in
                    total += Double(distance)
                    observation?.receive(.distanceComputed(source: source, destination: vertices[vertex], distance: distance))
                }
                guard !cancellation.hasRunOut else { return .incomplete }
                if search.order.count == count - 1 {
                    closeness[source] = closenessScore(count: count, total: total)
                } else {
                    closeness[source] = 0
                    // Every vertex reached from this source misses at least the same destinations.
                    if knownZero != nil {
                        for vertex in search.order { knownZero?[vertex] = true }
                    }
                }
            }
            guard !cancellation.hasRunOut else { return .incomplete }
            return CentralityResult(values: closeness, vertices: vertices)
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
