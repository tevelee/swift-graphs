#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Betweenness centrality algorithm implementation.
    ///
    /// Betweenness centrality measures how often a vertex appears on shortest paths
    /// between other vertices. Vertices with high betweenness act as bridges or bottlenecks
    /// in the network, making them critical for information flow.
    ///
    /// This implementation uses Brandes' algorithm, which efficiently computes betweenness
    /// by accumulating dependencies during a single BFS pass from each source vertex.
    ///
    /// - Complexity: O(V × (V + E)) time and O(V + E) auxiliary space.
    public struct BetweennessCentrality<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        /// Whether to normalize the centrality values.
        ///
        /// When normalized, values are scaled to the range [0, 1]:
        /// - Directed graphs: divided by `(V-1)(V-2)`
        /// - Undirected graphs (set `isDirected: false`): divided by `(V-1)(V-2)/2`
        public let normalized: Bool

        /// Whether the graph is directed.
        ///
        /// Set this to `false` for an undirected graph stored as both directions (each edge A→B
        /// has a reverse B→A). The raw sum and the number of possible pairs are both halved,
        /// so normalized scores are unchanged.
        public let isDirected: Bool

        /// Returns raw betweenness scores while preserving the directed pair convention.
        @inlinable
        public func unnormalized() -> Self { .init(normalized: false, isDirected: isDirected) }

        /// Creates a new betweenness centrality algorithm.
        ///
        /// - Parameters:
        ///   - normalized: Whether to normalize values (default: true)
        ///   - isDirected: Whether the graph is directed (default: true)
        @inlinable
        public init(normalized: Bool = true, isDirected: Bool = true) {
            self.normalized = normalized
            self.isDirected = isDirected
        }

        @inlinable
        public func centrality(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let betweenness = BetweennessCentralityRun(on: graph, normalized: normalized, isDirected: isDirected)
            return betweenness.compute(observation: observation)
        }
    }

    /// Brandes needs ratios of path counts. Keep a separate binary exponent because even
    /// small multigraphs can have more shortest paths than a finite Double can represent.
    @usableFromInline
    struct ShortestPathCount {
        private var coefficient: Double
        private var exponent = 0

        @usableFromInline
        init(_ value: Double) {
            coefficient = value
        }

        @usableFromInline
        mutating func add(_ other: Self) {
            let scale = max(exponent, other.exponent)
            let sum = scaled(to: scale) + other.scaled(to: scale)
            // At or below this limit even a single path's share is normal and
            // the next sum of two unscaled counts cannot overflow.
            if scale == 0 && sum <= 1 / Double.leastNormalMagnitude {
                coefficient = sum
                return
            }
            coefficient = sum.significand
            exponent = scale + sum.exponent
        }

        @usableFromInline
        func fraction(of total: Self) -> Double {
            if exponent == total.exponent { return coefficient / total.coefficient }
            guard coefficient != 0 else { return 0 }
            // Normalize an unscaled numerator before division so that
            // subnormal fractions round consistently across common factors.
            let shift = exponent + coefficient.exponent - total.exponent
            return Double(sign: .plus, exponent: shift, significand: coefficient.significand / total.coefficient)
        }

        private func scaled(to scale: Int) -> Double {
            exponent == scale ? coefficient : Double(sign: .plus, exponent: exponent - scale, significand: coefficient)
        }
    }

    extension BetweennessCentrality {
        /// An event emitted while betweenness centrality is computed.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event {
            /// A source vertex is about to be examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// A shortest path to a vertex was found.
            case shortestPathFound(source: Graph.VertexDescriptor, destination: Graph.VertexDescriptor, distance: Int)
        }

        /// Typed selectors for betweenness-centrality events.
        public enum EventCases {
            /// Selects examined source vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .vertexExamined
            }

            /// Selects newly found shortest paths.
            public static var shortestPathFound: AlgorithmEventCase<Event, (source: Graph.VertexDescriptor, destination: Graph.VertexDescriptor, distance: Int)>
            {
                .init {
                    guard case .shortestPathFound(let source, let destination, let distance) = $0 else { return nil }
                    return (source, destination, distance)
                }
            }
        }
    }

    extension BetweennessCentrality.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    /// One run of ``BetweennessCentrality`` over a graph.
    @usableFromInline
    struct BetweennessCentralityRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias Event = BetweennessCentrality<Graph>.Event

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let normalized: Bool
        @usableFromInline
        let isDirected: Bool

        @inlinable
        init(on graph: Graph, normalized: Bool, isDirected: Bool = true) {
            self.graph = graph
            self.normalized = normalized
            self.isDirected = isDirected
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
            var scores = Array(repeating: 0.0, count: count)
            guard count > 2 else { return CentralityResult(values: Dictionary(uniqueKeysWithValues: zip(vertices, scores)), vertices: vertices) }

            var search = CentralitySearch(graph, index: index)
            var pathCounts = Array(repeating: ShortestPathCount(0), count: count)
            var predecessors = Array(repeating: [Int](), count: count)
            var dependencies = IndexedPropertyMap<Int, Double>(count: count, repeating: 0)
            for (i, source) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return .incomplete }
                observation?.receive(.vertexExamined(source))
                pathCounts[i] = ShortestPathCount(1)
                search.run(
                    from: i,
                    onDiscovery: { vertex, distance in
                        observation?.receive(.shortestPathFound(source: source, destination: vertices[vertex], distance: distance))
                    },
                    onNextLevelEdge: { from, to in
                        let count = pathCounts[from]
                        pathCounts[to].add(count)
                        predecessors[to].append(from)
                    }
                )
                guard !cancellation.hasRunOut else { return .incomplete }
                accumulateDependencies(
                    cancellation: cancellation,
                    order: search.order,
                    predecessors: { predecessors[$0] },
                    pathCounts: { pathCounts[$0] },
                    dependencies: &dependencies,
                    addScore: { scores[$0] += $1 }
                )
                guard !cancellation.hasRunOut else { return .incomplete }
                // Only clear reached vertices. The source receives dependencies but never contributes a score.
                dependencies[i] = 0
                pathCounts[i] = ShortestPathCount(0)
                for vertex in search.order {
                    dependencies[vertex] = 0
                    pathCounts[vertex] = ShortestPathCount(0)
                    predecessors[vertex].removeAll(keepingCapacity: true)
                }
            }
            return betweennessScores(
                Dictionary(uniqueKeysWithValues: zip(vertices, scores)),
                vertices: vertices.elements,
                normalized: normalized,
                isDirected: isDirected
            )
        }
    }

    @inlinable
    func accumulateDependencies<Vertex>(
        cancellation: GraphCancellation,
        order: [Vertex],
        predecessors: (Vertex) -> [Vertex],
        pathCounts: (Vertex) -> ShortestPathCount,
        dependencies: inout some MutablePropertyMap<Vertex, Double>,
        addScore: (Vertex, Double) -> Void
    ) {
        for v in order.reversed() {
            if cancellation.hasRunOut { return }
            let pathCount = pathCounts(v)
            let delta = 1.0 + dependencies[v]
            for pred in predecessors(v) {
                if cancellation.hasRunOut { return }
                dependencies[pred] += pathCounts(pred).fraction(of: pathCount) * delta
            }
            addScore(v, dependencies[v])
        }
    }

    @usableFromInline
    func betweennessScores<Vertex: Hashable>(
        _ values: [Vertex: Double],
        vertices: [Vertex],
        normalized: Bool,
        isDirected: Bool
    ) -> CentralityResult<Vertex> {
        var betweenness = values
        // Undirected raw sums count pairs twice. For normalized scores that
        // factor cancels with the corresponding adjustment to the pair count.
        let n = Double(values.count)
        let factor = normalized ? 1 / ((n - 1) * (n - 2)) : (isDirected ? 1.0 : 0.5)
        if factor != 1.0 {
            for vertex in values.keys {
                betweenness[vertex] = betweenness[vertex, default: 0.0] * factor
            }
        }

        return CentralityResult(values: betweenness, vertices: vertices)
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension BetweennessCentrality.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }
#endif
