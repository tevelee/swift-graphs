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

                // Single-source shortest paths using BFS
                var distances = [source: 0]
                var pathCounts = [source: ShortestPathCount(1)]
                var predecessors: [Graph.VertexDescriptor: [Graph.VertexDescriptor]] = [:]
                var order = [source]
                var next = 0
                while next < order.count {
                    let v = order[next]
                    next += 1
                    guard let count = pathCounts[v], let vDistance = distances[v] else { continue }

                    for edge in graph.outgoingEdges(of: v) {
                        guard let w = graph.destination(of: edge) else { continue }

                        // Discover w for the first time
                        if distances[w] == nil {
                            let wDistance = vDistance + 1
                            distances[w] = wDistance
                            order.append(w)
                            observation?.receive(.shortestPathFound(source: source, destination: w, distance: wDistance))
                        }

                        // Count shortest paths to w through v
                        if distances[w] == vDistance + 1 {
                            pathCounts[w, default: ShortestPathCount(0)].add(count)
                            predecessors[w, default: []].append(v)
                        }
                    }
                }

                // BFS already discovered the reachable vertices in distance order.
                // Each predecessor is one level earlier, so ties can be visited in either order.
                var dependencies: [Graph.VertexDescriptor: Double] = [:]
                for v in order.dropFirst().reversed() {
                    guard let preds = predecessors[v], let pathCount = pathCounts[v] else { continue }
                    let delta = 1.0 + (dependencies[v] ?? 0.0)

                    for pred in preds {
                        guard let predPathCount = pathCounts[pred] else { continue }
                        dependencies[pred, default: 0.0] += predPathCount.fraction(of: pathCount) * delta
                    }

                    betweenness[v, default: 0.0] += dependencies[v] ?? 0.0
                }
            }

            // Undirected raw sums count pairs twice. For normalized scores that
            // factor cancels with the corresponding adjustment to the pair count.
            let n = Double(vertices.count)
            let factor = normalized ? 1 / ((n - 1) * (n - 2)) : (isDirected ? 1.0 : 0.5)
            if factor != 1.0 {
                for vertex in vertices {
                    betweenness[vertex] = betweenness[vertex, default: 0.0] * factor
                }
            }

            return CentralityResult(values: betweenness)
        }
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
