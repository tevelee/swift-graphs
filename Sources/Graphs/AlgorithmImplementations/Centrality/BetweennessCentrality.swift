#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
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
    public struct BetweennessCentralityAlgorithm<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm where Graph.VertexDescriptor: Hashable {
        public typealias Event = BetweennessCentrality<Graph>.Event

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
            let betweenness = BetweennessCentrality(on: graph, normalized: normalized, isDirected: isDirected)
            return betweenness.compute(observation: observation)
        }
    }

    /// Brandes needs ratios of path counts. Keep a separate binary exponent because even
    /// small multigraphs can have more shortest paths than a finite Double can represent.
    @usableFromInline
    struct ShortestPathCount {
        private var significand: Double
        private var exponent = 0

        @usableFromInline
        init(_ value: Double) {
            significand = value
        }

        @usableFromInline
        mutating func add(_ other: Self) {
            let scale = max(exponent, other.exponent)
            let sum = scaled(to: scale) + other.scaled(to: scale)
            significand = sum.significand
            exponent = scale + sum.exponent
        }

        @usableFromInline
        func fraction(of total: Self) -> Double {
            Double(sign: .plus, exponent: exponent - total.exponent, significand: significand / total.significand)
        }

        private func scaled(to scale: Int) -> Double {
            exponent == scale ? significand : Double(sign: .plus, exponent: exponent - scale, significand: significand)
        }
    }

    /// Betweenness centrality computation implementation using Brandes' algorithm.
    public struct BetweennessCentrality<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        /// An event emitted while betweenness centrality is computed.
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
                .init {
                    guard case .vertexExamined(let vertex) = $0 else { return nil }
                    return vertex
                }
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

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let normalized: Bool
        @usableFromInline
        let isDirected: Bool

        @inlinable
        public init(on graph: Graph, normalized: Bool, isDirected: Bool = true) {
            self.graph = graph
            self.normalized = normalized
            self.isDirected = isDirected
        }

        @inlinable
        public func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let vertices = Array(graph.vertices())

            var betweenness = Dictionary(uniqueKeysWithValues: vertices.lazy.map { ($0, 0.0) })
            guard vertices.count > 2 else { return CentralityResult(values: betweenness) }

            // Brandes' algorithm: for each source vertex, compute shortest paths
            for source in vertices {
                if graph.hasRunOut { break }
                observation?.receive(.vertexExamined(source))

                var distances = SparsePropertyMap<Graph.VertexDescriptor, Int>()
                var pathCounts = DictionaryPropertyMap<Graph.VertexDescriptor, ShortestPathCount>(defaultValue: ShortestPathCount(0))
                pathCounts[source] = ShortestPathCount(1)
                var predecessors: [Graph.VertexDescriptor: [Graph.VertexDescriptor]] = [:]
                var order: [Graph.VertexDescriptor] = []
                graph.recordDistances(
                    fromAnyOf: CollectionOfOne(source),
                    storingIn: &distances,
                    onDiscovery: { vertex, distance in
                        order.append(vertex)
                        observation?.receive(.shortestPathFound(source: source, destination: vertex, distance: distance))
                    },
                    onNextLevelEdge: { from, to in
                        let count = pathCounts[from]
                        pathCounts[to].add(count)
                        predecessors[to, default: []].append(from)
                    }
                )

                // BFS already discovered the reachable vertices in distance order.
                // Each predecessor is one level earlier, so ties can be visited in either order.
                accumulateDependencies(order: order, predecessors: predecessors, pathCounts: pathCounts, into: &betweenness)
            }
            return betweennessScores(betweenness, normalized: normalized, isDirected: isDirected)
        }
    }

    @usableFromInline
    func accumulateDependencies<Vertex: Hashable>(
        order: [Vertex],
        predecessors: [Vertex: [Vertex]],
        pathCounts: DictionaryPropertyMap<Vertex, ShortestPathCount>,
        into betweenness: inout [Vertex: Double]
    ) {
        var dependencies = DictionaryPropertyMap<Vertex, Double>(defaultValue: 0)
        for v in order.reversed() {
            let pathCount = pathCounts[v]
            let delta = 1.0 + dependencies[v]

            for pred in predecessors[v, default: []] {
                dependencies[pred] += pathCounts[pred].fraction(of: pathCount) * delta
            }

            betweenness[v, default: 0.0] += dependencies[v]
        }
    }

    @usableFromInline
    func betweennessScores<Vertex: Hashable>(
        _ values: [Vertex: Double],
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

        return CentralityResult(values: betweenness)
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
