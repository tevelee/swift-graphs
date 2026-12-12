#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import DequeModule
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
    /// - Complexity: O(V × E) for unweighted graphs, O(V × E + V² log V) for weighted graphs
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
        /// has a reverse B→A). Brandes' algorithm then reaches every unordered pair twice, so raw
        /// and normalized values are halved to count each pair once, as the undirected definition does.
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

            // Handle empty graph
            guard !vertices.isEmpty else {
                return CentralityResult(values: [:])
            }

            // Handle single vertex graph
            guard vertices.count > 1 else {
                return CentralityResult(values: [vertices[0]: 0.0])
            }

            // Handle two vertex graph
            guard vertices.count > 2 else {
                let result: [Graph.VertexDescriptor: Double] = [
                    vertices[0]: 0.0,
                    vertices[1]: 0.0,
                ]
                return CentralityResult(values: result)
            }

            var betweenness: [Graph.VertexDescriptor: Double] = Dictionary(uniqueKeysWithValues: vertices.map { ($0, 0.0) })

            // Brandes' algorithm: for each source vertex, compute shortest paths
            for source in vertices {
                if graph.hasRunOut { break }
                observation?.receive(.vertexExamined(source))

                // Single-source shortest paths using BFS
                var distances: [Graph.VertexDescriptor: Int] = [:]
                var pathCounts = [source: ShortestPathCount(1)]
                var predecessors: [Graph.VertexDescriptor: [Graph.VertexDescriptor]] = [:]
                var queue: Deque<Graph.VertexDescriptor> = [source]

                distances[source] = 0

                while let v = queue.popFirst() {
                    guard let count = pathCounts[v], let vDistance = distances[v] else { continue }

                    for edge in graph.outgoingEdges(of: v) {
                        guard let w = graph.destination(of: edge) else { continue }

                        // Discover w for the first time
                        if distances[w] == nil {
                            let wDistance = vDistance + 1
                            distances[w] = wDistance
                            queue.append(w)
                            observation?.receive(.shortestPathFound(source: source, destination: w, distance: wDistance))
                        }

                        // Count shortest paths to w through v
                        if distances[w] == vDistance + 1 {
                            pathCounts[w, default: ShortestPathCount(0)].add(count)
                            predecessors[w, default: []].append(v)
                        }
                    }
                }

                // Accumulate dependencies (Brandes' algorithm)
                var dependencies: [Graph.VertexDescriptor: Double] = Dictionary(uniqueKeysWithValues: vertices.map { ($0, 0.0) })

                // Process vertices in reverse order of distance
                let sortedVertices = vertices.filter { distances[$0] != nil }
                    .sorted { (distances[$0] ?? Int.max) > (distances[$1] ?? Int.max) }

                for v in sortedVertices {
                    guard let preds = predecessors[v], !preds.isEmpty else { continue }
                    guard let pathCount = pathCounts[v] else { continue }

                    let delta = 1.0 + (dependencies[v] ?? 0.0)

                    for pred in preds {
                        guard let predPathCount = pathCounts[pred] else { continue }
                        dependencies[pred, default: 0.0] += predPathCount.fraction(of: pathCount) * delta
                    }

                    if v != source {
                        betweenness[v, default: 0.0] += dependencies[v] ?? 0.0
                    }
                }
            }

            // The sums run over ordered pairs. An undirected graph stored as both directions reaches
            // every unordered pair twice, so count each pair once by halving.
            let pairWeight = isDirected ? 1.0 : 0.5
            var factor = pairWeight
            if normalized {
                let n = Double(vertices.count)
                // Pairs that exclude a vertex: (n-1)(n-2) ordered, or (n-1)(n-2)/2 unordered.
                let pairCount = isDirected ? (n - 1) * (n - 2) : (n - 1) * (n - 2) / 2.0
                factor = pairCount > 0 ? pairWeight / pairCount : 0.0
            }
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
