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
            let vertices = Array(graph.vertices())
            let index = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            var outgoing = Array(repeating: [Int](), count: vertices.count)
            var incoming = outgoing
            for (v, vertex) in vertices.enumerated() {
                for neighbor in graph.successors(of: vertex) {
                    guard let w = index[neighbor] else { continue }
                    outgoing[v].append(w)
                    incoming[w].append(v)
                }
            }

            // In an undirected view each edge supplies two oriented incidences.
            // The directed modularity formula then gives the undirected score as well.
            let m = Double(outgoing.reduce(0) { $0 + $1.count })
            var membership = Array(vertices.indices)
            var outVolume = outgoing.map { Double($0.count) }
            var inVolume = incoming.map { Double($0.count) }
            var phase = 0
            var modularity = 0.0
            var improved: Bool

            repeat {
                observation?.receive(.phaseStarted(phase))
                improved = false
                for v in vertices.indices {
                    let home = membership[v]
                    let outDegree = Double(outgoing[v].count)
                    let inDegree = Double(incoming[v].count)
                    // Self-loops are internal both before and after a move.
                    var links: [Int: Int] = [:]
                    for w in outgoing[v] where w != v { links[membership[w], default: 0] += 1 }
                    for w in incoming[v] where w != v { links[membership[w], default: 0] += 1 }
                    outVolume[home] -= outDegree
                    inVolume[home] -= inDegree

                    // The change in Q times m² is the difference of the two insertion scores.
                    func insertionScore(_ community: Int) -> Double {
                        Double(links[community, default: 0]) * m
                            - resolution * (outDegree * inVolume[community] + inDegree * outVolume[community])
                    }
                    var best = home
                    var bestScore = insertionScore(home)
                    for candidate in links.keys {
                        let score = insertionScore(candidate)
                        if score > bestScore || (score == bestScore && best != home && candidate < best) {
                            best = candidate
                            bestScore = score
                        }
                    }
                    outVolume[best] += outDegree
                    inVolume[best] += inDegree
                    if best != home {
                        membership[v] = best
                        improved = true
                        observation?.receive(.vertexMoved(vertex: vertices[v], community: best))
                    }
                }

                if m > 0 {
                    var internalArcs = 0
                    var expectedNumerator = 0.0
                    for v in vertices.indices {
                        for w in outgoing[v] where membership[w] == membership[v] { internalArcs += 1 }
                        expectedNumerator += outVolume[v] * inVolume[v]
                    }
                    // Normalize the expected fraction before scaling it by the resolution.
                    modularity = Double(internalArcs) / m - resolution * (expectedNumerator / (m * m))
                }
                observation?.receive(.iterationCompleted(phase: phase, modularity: modularity))
                if improved { observation?.receive(.modularityImproved(modularity)) }
                phase += 1
            } while improved && !graph.hasRunOut

            // Dictionary order follows storage addresses, so communities are listed by their first vertex instead.
            let groups = Dictionary(grouping: vertices.indices) { membership[$0] }.values.sorted { $0[0] < $1[0] }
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
