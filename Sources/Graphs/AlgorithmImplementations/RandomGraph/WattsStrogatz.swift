#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    /// Watts-Strogatz random graph generation algorithm.
    ///
    /// This algorithm generates small-world networks by starting with a regular
    /// ring lattice and randomly rewiring edges with a given probability.
    /// The lattice joins each vertex to its `averageDegree / 2` nearest vertices on each side,
    /// or to every other vertex when the ring is shorter. Rewiring moves an edge to a vertex its
    /// source is not joined to, so the graph never joins a pair twice or has a self-loop. If the graph
    /// refuses the moved edge, the edge stays where it was.
    ///
    /// - Complexity: O(V * k) where V is the number of vertices and k is the average degree
    public struct WattsStrogatz<
        Graph: MutableGraph
    > where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor

        /// An event emitted while generating a Watts-Strogatz graph.
        public enum Event {
            /// A vertex was added.
            case vertexAdded(Vertex)
            /// A ring-lattice edge was created.
            case ringEdgeCreated(source: Vertex, destination: Vertex)
            /// An edge was rewired to a new destination.
            case edgeRewired(source: Vertex, oldDestination: Vertex, newDestination: Vertex)
            /// Rewiring an edge was skipped.
            case rewiringSkipped(source: Vertex, destination: Vertex, reason: String)
        }

        /// Typed selectors for Watts-Strogatz events.
        public enum EventCases {
            /// Selects added vertices.
            public static var vertexAdded: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexAdded(let vertex) = $0 else { return nil }
                    return vertex
                }
            }

            /// Selects ring-lattice edges.
            public static var ringEdgeCreated: AlgorithmEventCase<Event, (source: Vertex, destination: Vertex)> {
                .init {
                    guard case .ringEdgeCreated(let source, let destination) = $0 else { return nil }
                    return (source, destination)
                }
            }

            /// Selects rewired edges.
            public static var edgeRewired: AlgorithmEventCase<Event, (source: Vertex, oldDestination: Vertex, newDestination: Vertex)> {
                .init {
                    guard case .edgeRewired(let source, let oldDestination, let newDestination) = $0 else { return nil }
                    return (source, oldDestination, newDestination)
                }
            }

            /// Selects skipped rewiring attempts.
            public static var rewiringSkipped: AlgorithmEventCase<Event, (source: Vertex, destination: Vertex, reason: String)> {
                .init {
                    guard case .rewiringSkipped(let source, let destination, let reason) = $0 else { return nil }
                    return (source, destination, reason)
                }
            }
        }

        /// The result of the Watts-Strogatz algorithm.
        @usableFromInline
        struct Result {
            @usableFromInline
            let graph: Graph
            @usableFromInline
            let vertices: [Vertex]
            @usableFromInline
            let initialEdges: [(Vertex, Vertex)]
            @usableFromInline
            let rewiredEdges: [(Vertex, Vertex)]
            @usableFromInline
            let rewiringProbability: Double
        }

        /// The target average degree for the generated graph.
        @usableFromInline
        let averageDegree: Double
        /// The probability of rewiring each edge.
        @usableFromInline
        let rewiringProbability: Double

        /// Creates a new Watts-Strogatz algorithm.
        ///
        /// - Parameters:
        ///   - averageDegree: The target average degree for the generated graph
        ///   - rewiringProbability: The probability of rewiring each edge (0.0 to 1.0)
        @inlinable
        public init(averageDegree: Double, rewiringProbability: Double) {
            self.averageDegree = averageDegree
            self.rewiringProbability = rewiringProbability
        }

        /// Appends a random Watts-Strogatz graph to an existing graph.
        ///
        /// - Parameters:
        ///   - graph: The graph to append to (modified in place)
        ///   - vertexCount: The number of vertices to add
        ///   - generator: The random number generator to use
        ///   - observation: An optional observation of algorithm progress.
        @inlinable
        public func appendRandomGraph<RNG: RandomNumberGenerator>(
            into graph: inout Graph,
            vertexCount: Int,
            using generator: inout RNG,
            observation: AlgorithmObservation<Event>? = nil
        ) {
            guard vertexCount > 0 else { return }

            // Add vertices
            var vertices: [Vertex] = []
            for _ in 0 ..< vertexCount {
                let vertex = graph.addVertex()
                observation?.receive(.vertexAdded(vertex))
                vertices.append(vertex)
            }

            // Create initial regular ring lattice; store edge descriptors for later rewiring
            // Later laps only repeat the same ordered pairs.
            let k = Int(min(Double(vertexCount - 1), max(0, averageDegree / 2)))
            var initialEdges: [(edgeDescriptor: Graph.EdgeDescriptor, source: Int, target: Int)] = []
            var joined: Set<[Int]> = []
            var degrees = Array(repeating: 0, count: vertexCount)
            for i in 0 ..< vertexCount {
                for j in stride(from: 1, through: k, by: 1) {
                    let targetIndex = (i + j) % vertexCount
                    // On a ring of at most 2k vertices, offsets wrap onto the vertex itself or onto a joined pair.
                    let pair = [min(i, targetIndex), max(i, targetIndex)]
                    guard targetIndex != i, !joined.contains(pair) else { continue }
                    let source = vertices[i]
                    let target = vertices[targetIndex]
                    if let edgeDescriptor = graph.addEdge(from: source, to: target) {
                        observation?.receive(.ringEdgeCreated(source: source, destination: target))
                        initialEdges.append((edgeDescriptor: edgeDescriptor, source: i, target: targetIndex))
                        joined.insert(pair)
                        degrees[i] += 1
                        degrees[targetIndex] += 1
                    }
                }
            }

            // Rewire edges with probability p: move the edge to a vertex its source is not joined to
            for initialEdge in initialEdges {
                let source = vertices[initialEdge.source]
                let oldTarget = vertices[initialEdge.target]
                if Double.random(in: 0 ..< 1, using: &generator) < rewiringProbability {
                    let s = initialEdge.source
                    if degrees[s] < vertexCount - 1 {
                        var t: Int
                        repeat {
                            t = Int.random(in: 0 ..< vertexCount, using: &generator)
                        } while t == s || joined.contains([min(s, t), max(s, t)])
                        graph.remove(edge: initialEdge.edgeDescriptor)
                        guard graph.addEdge(from: source, to: vertices[t]) != nil else {
                            graph.addEdge(from: source, to: oldTarget)
                            observation?.receive(
                                .rewiringSkipped(source: source, destination: oldTarget, reason: "The graph refused the new edge")
                            )
                            continue
                        }
                        joined.remove([min(s, initialEdge.target), max(s, initialEdge.target)])
                        joined.insert([min(s, t), max(s, t)])
                        degrees[initialEdge.target] -= 1
                        degrees[t] += 1
                        observation?.receive(.edgeRewired(source: source, oldDestination: oldTarget, newDestination: vertices[t]))
                    } else {
                        observation?.receive(
                            .rewiringSkipped(source: source, destination: oldTarget, reason: "Source is joined to every other vertex")
                        )
                    }
                } else {
                    observation?.receive(.rewiringSkipped(source: source, destination: oldTarget, reason: "Probability check failed"))
                }
            }
        }
    }

#endif
