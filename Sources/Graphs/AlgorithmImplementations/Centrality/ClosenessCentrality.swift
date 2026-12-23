#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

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
    public struct ClosenessCentrality<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm where Graph.VertexDescriptor: Hashable {
        /// The most cores to use, or nil for all of them.
        @usableFromInline var coreLimit: Int? = 1

        /// Creates a new closeness centrality algorithm.
        @inlinable
        public init() {}

        /// Searches from several vertices at the same time, each on its own core. The scores stay exactly the same.
        ///
        /// ```swift
        /// let scores = graph.centrality(using: .closeness().multicore())
        /// ```
        ///
        /// The call still returns when all scores are ready. It reads the graph on the calling thread before the
        /// searches start. An observed run uses one core, so that its events arrive in order.
        ///
        /// - Parameter limit: The most cores to use at once. Leave it out to use every core.
        /// - Returns: The same strategy, running on several cores.
        /// - Precondition: `limit` is at least one.
        public func multicore(limit: Int? = nil) -> Self {
            precondition(limit.map { $0 > 0 } ?? true, "A search needs at least one core.")
            var copy = self
            copy.coreLimit = limit
            return copy
        }

        @inlinable
        public func centrality(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CentralityResult<Graph.VertexDescriptor> {
            var closeness = ClosenessCentralityRun(on: graph)
            // Events have to arrive one at a time and in source order.
            if observation == nil { closeness.coreLimit = coreLimit }
            return closeness.compute(observation: observation)
        }
    }

    extension ClosenessCentrality {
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

    /// One run of ``ClosenessCentrality`` over a graph.
    @usableFromInline
    struct ClosenessCentralityRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Event = ClosenessCentrality<Graph>.Event

        @usableFromInline
        let graph: Graph
        @usableFromInline
        var coreLimit: Int? = 1

        @inlinable
        init(on graph: Graph) {
            self.graph = graph
        }

        @inlinable
        func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
            let index = graph.centralityIndex()
            let vertices = index.descriptors
            guard !cancellation.hasRunOut else { return CentralityResult(values: [:]) }
            let count = vertices.count
            var closeness: [Graph.VertexDescriptor: Double] = [:]
            guard count > 1 else {
                if let vertex = vertices.first { closeness[vertex] = 0 }
                return CentralityResult(values: closeness, vertices: vertices)
            }
            var search = CentralitySearch(graph, index: index)
            let cores = coreCount(limit: coreLimit, vertexCount: count, edgeCount: search.rows.neighbors.count)
            guard cores == 1 else {
                let team = CoreTeam(size: cores, cancellation: cancellation) { [search] in search.separateCopy() }
                let scores = team.rows(for: 0 ..< count) { search, i -> Double? in
                    var total = 0.0
                    search.run(from: i) { _, distance in total += Double(distance) }
                    guard !cancellation.hasRunOut else { return nil }
                    return search.order.count == count - 1 ? closenessScore(count: count, total: total) : 0
                }
                guard let scores else { return CentralityResult(values: [:]) }
                return CentralityResult(values: Dictionary(uniqueKeysWithValues: zip(vertices, scores)), vertices: vertices)
            }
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
