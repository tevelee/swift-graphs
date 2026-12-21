#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Louvain algorithm for community detection.
    ///
    /// This algorithm moves vertices between neighboring communities to improve resolution-adjusted modularity.
    /// Directed graphs use in-degree and out-degree. An undirected view gives the usual undirected modularity.
    ///
    /// - Complexity: O(n log n) in typical cases
    public struct LouvainCommunityDetection<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>
    where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while Louvain community detection advances.
        public enum Event {
            /// A phase started.
            case phaseStarted(Int)
            /// A vertex moved to another community.
            case vertexMoved(vertex: Vertex, community: Int)
            /// Modularity improved to the supplied value.
            case modularityImproved(Double)
            /// An iteration completed with the supplied modularity.
            case iterationCompleted(phase: Int, modularity: Double)
        }

        /// Typed selectors for Louvain events.
        public enum EventCases {
            /// Selects phase starts.
            public static var phaseStarted: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .phaseStarted(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects vertex moves.
            public static var vertexMoved: AlgorithmEventCase<Event, (vertex: Vertex, community: Int)> {
                .init {
                    guard case .vertexMoved(let vertex, let community) = $0 else { return nil }
                    return (vertex, community)
                }
            }

            /// Selects modularity improvements.
            public static var modularityImproved: AlgorithmEventCase<Event, Double> {
                .init {
                    guard case .modularityImproved(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects completed iterations.
            public static var iterationCompleted: AlgorithmEventCase<Event, (phase: Int, modularity: Double)> {
                .init {
                    guard case .iterationCompleted(let phase, let modularity) = $0 else { return nil }
                    return (phase, modularity)
                }
            }
        }

        /// The graph to detect communities in.
        @usableFromInline
        let graph: Graph

        /// Resolution parameter (default: 1.0).
        @usableFromInline
        let resolution: Double
        @usableFromInline typealias Ordering = (Graph, [Vertex]) -> (visits: [Vertex], rows: OrderingRows<Graph>?)
        @usableFromInline var order: Ordering?
        @usableFromInline var strength: CostDefinition<Graph, Double>?

        /// Creates a new Louvain community detection algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to detect communities in
        ///   - resolution: Resolution parameter for modularity optimization
        @inlinable
        public init(on graph: Graph, resolution: Double = 1.0) {
            self.graph = graph
            self.resolution = resolution
        }

        /// Detects communities using the Louvain method.
        ///
        /// - Parameter observation: An optional algorithm observation.
        /// - Returns: The community detection result. Each community lists its vertices in the graph's vertex
        ///   order, and communities are listed by their first vertex.
        @inlinable
        public func detectCommunities(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CommunityDetectionResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .init(communities: []) }
            let vertices = Array(graph.vertices())
            let index = VertexOrdering(orderedVertices: vertices).vertexPositions
            let visits: [Int]
            guard !cancellation.hasRunOut else { return .init(communities: []) }
            let prepared = order?(graph, vertices)
            guard !cancellation.hasRunOut else { return .init(communities: []) }
            if let order = prepared?.visits {
                let indices = order.compactMap { index[$0] }
                visits = indices.count == vertices.count && Set(indices).count == vertices.count ? indices : Array(vertices.indices)
            } else {
                visits = Array(vertices.indices)
            }
            var outgoing = Array(repeating: [(Int, Double)](), count: vertices.count)
            var incoming = outgoing
            var largest = 0.0
            func collect<Rows: IncidenceGraph<Vertex, Edge>>(_ rows: Rows) {
                for (v, vertex) in vertices.enumerated() {
                    guard !cancellation.hasRunOut else { return }
                    rows.forEachDestination(from: vertex, cancellation: cancellation) { edge, end in
                        guard let w = index[end] else { return }
                        let value = strength?.strength(of: edge, in: graph) ?? 1
                        guard value > 0 else { return }
                        largest = max(largest, value)
                        outgoing[v].append((w, value))
                    }
                }
            }
            if let rows = prepared?.rows { collect(rows) } else { collect(graph) }

            guard !cancellation.hasRunOut else { return .init(communities: []) }

            // Dividing by the largest weight can round equal link sums differently.
            // Its power of two keeps the largest strength below two without rounding
            // representable binary ratios. Empty and all-zero inputs have no rows to scale.
            let scale = largest.binade
            var outStrength = Array(repeating: 0.0, count: vertices.count)
            var inStrength = outStrength
            for v in vertices.indices {
                guard !cancellation.hasRunOut else { return .init(communities: []) }
                for i in outgoing[v].indices {
                    let (w, raw) = outgoing[v][i]
                    let value = raw / scale
                    outgoing[v][i].1 = value
                    incoming[w].append((v, value))
                    outStrength[v] += value
                    inStrength[w] += value
                }
            }
            return optimize(vertices: vertices, visits: visits, outgoing: (outgoing, outStrength), incoming: (incoming, inStrength), observation: observation)
        }

        // FastTwoSum takes the larger magnitude first.
        @usableFromInline
        static func sumError(_ a: Double, _ b: Double, sum: Double) -> Double {
            abs(a) >= abs(b) ? (a - sum) + b : (b - sum) + a
        }

        // Keep the low bits lost to rounding the products and their sum. Scaling
        // protects the inputs, but equal insertion scores can still differ by an ulp.
        @usableFromInline
        static func weightedScore(
            links: Double,
            total: Double,
            outgoing: Double,
            incoming: Double,
            outVolume: Double,
            inVolume: Double,
            resolution: Double
        ) -> Double {
            let first = outgoing * inVolume
            let second = incoming * outVolume
            let expected = first + second
            let additionError = sumError(first, second, sum: expected)
            let productError = (-first).addingProduct(outgoing, inVolume) + (-second).addingProduct(incoming, outVolume)
            let observed = links * total
            let difference = observed.addingProduct(-resolution, expected)
            let observedError = (-observed).addingProduct(links, total)
            return (difference + observedError).addingProduct(-resolution, additionError + productError)
        }

        // All graph and strength reads are complete. Poll cancellation during the
        // buffered passes as well, including between events on the last iteration.
        @inlinable
        func optimize(
            vertices: [Vertex],
            visits: [Int],
            outgoing: (rows: [[(Int, Double)]], strength: [Double]),
            incoming: (rows: [[(Int, Double)]], strength: [Double]),
            observation: AlgorithmObservation<Event>?
        ) -> CommunityDetectionResult<Vertex> {
            let cancellation = GraphCancellation(Graph.self)
            let m = outgoing.strength.reduce(0, +)
            var membership = Array(vertices.indices)
            var outVolume = outgoing.strength
            var inVolume = incoming.strength
            // Community IDs are original vertex positions. Reset only the slots
            // used by this vertex, including links that scaled down to zero.
            var links = [Double?](repeating: nil, count: vertices.count)
            var candidates: [Int] = []
            var phase = 0
            var modularity = 0.0
            var improved: Bool

            repeat {
                guard !cancellation.hasRunOut else { return .init(communities: []) }
                observation?.receive(.phaseStarted(phase))
                improved = false
                for v in visits {
                    guard !cancellation.hasRunOut else { return .init(communities: []) }
                    let home = membership[v]
                    let outDegree = outgoing.strength[v]
                    let inDegree = incoming.strength[v]
                    // Self-loops are internal both before and after a move.
                    func accumulate(_ row: [(Int, Double)]) {
                        for (w, value) in row where w != v {
                            let community = membership[w]
                            if links[community] == nil { candidates.append(community) }
                            links[community] = (links[community] ?? 0) + value
                        }
                    }
                    accumulate(outgoing.rows[v])
                    accumulate(incoming.rows[v])
                    outVolume[home] -= outDegree
                    inVolume[home] -= inDegree

                    // The change in Q times m² is the difference of the two insertion scores.
                    func insertionScore(_ community: Int) -> Double {
                        let weight = links[community] ?? 0
                        if strength == nil {
                            return weight * m - resolution * (outDegree * inVolume[community] + inDegree * outVolume[community])
                        }
                        return Self.weightedScore(
                            links: weight,
                            total: m,
                            outgoing: outDegree,
                            incoming: inDegree,
                            outVolume: outVolume[community],
                            inVolume: inVolume[community],
                            resolution: resolution
                        )
                    }
                    var best = home
                    var bestScore = insertionScore(home)
                    for candidate in candidates {
                        let score = insertionScore(candidate)
                        links[candidate] = nil
                        if score > bestScore || (score == bestScore && best != home && candidate < best) {
                            best = candidate
                            bestScore = score
                        }
                    }
                    candidates.removeAll(keepingCapacity: true)
                    outVolume[best] += outDegree
                    inVolume[best] += inDegree
                    if best != home {
                        guard !cancellation.hasRunOut else { return .init(communities: []) }
                        membership[v] = best
                        improved = true
                        observation?.receive(.vertexMoved(vertex: vertices[v], community: best))
                    }
                }

                let previous = modularity
                if m > 0 {
                    var internalArcs = 0.0
                    var expectedNumerator = 0.0
                    var expectedError = 0.0
                    for v in vertices.indices {
                        guard !cancellation.hasRunOut else { return .init(communities: []) }
                        for (w, value) in outgoing.rows[v] where membership[w] == membership[v] { internalArcs += value }
                        let product = outVolume[v] * inVolume[v]
                        let sum = expectedNumerator + product
                        if strength != nil {
                            expectedError +=
                                (-product).addingProduct(outVolume[v], inVolume[v])
                                + Self.sumError(expectedNumerator, product, sum: sum)
                        }
                        expectedNumerator = sum
                    }
                    expectedNumerator += expectedError
                    // Normalize the expected fraction before scaling it by the resolution.
                    modularity = internalArcs / m - resolution * (expectedNumerator / (m * m))
                }
                // Tiny weighted gains can disappear on rounding. Stop if a full pass stalls.
                if strength != nil && phase > 0 && modularity <= previous { improved = false }
                guard !cancellation.hasRunOut else { return .init(communities: []) }
                observation?.receive(.iterationCompleted(phase: phase, modularity: modularity))
                guard !cancellation.hasRunOut else { return .init(communities: []) }
                if improved { observation?.receive(.modularityImproved(modularity)) }
                phase += 1
            } while improved
            guard !cancellation.hasRunOut else { return .init(communities: []) }

            // Dictionary order follows storage addresses, so communities are listed by their first vertex instead.
            let members = Dictionary(grouping: vertices.indices) { membership[$0] }
            let groups = members.values.sorted { $0[0] < $1[0] }
            return CommunityDetectionResult(communities: groups.map { $0.map { vertices[$0] } }, modularity: modularity)
        }
    }

    extension LouvainCommunityDetection: CommunityDetectionAlgorithm {
        @inlinable
        public func detectCommunities(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CommunityDetectionResult<Graph.VertexDescriptor> {
            LouvainCommunityDetectionAlgorithm<Graph>(resolution: resolution)
                .detectCommunities(in: graph, observation: observation)
        }
    }
#endif
