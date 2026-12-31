#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    /// Watts-Strogatz random graph generation algorithm.
    ///
    /// This algorithm generates small-world networks by starting with a regular
    /// ring lattice and randomly rewiring edges with a given probability.
    /// The lattice joins each vertex to its `averageDegree / 2` nearest vertices on each side,
    /// or to every other vertex when the ring is shorter. Rewiring moves an edge to a vertex its
    /// source is not joined to, so the graph never joins a pair twice or has a self-loop. If the graph
    /// refuses the moved edge, the original edge stays in place. The graph must accept the
    /// replacement while the original edge is still present for a move to succeed.
    ///
    /// - Complexity: O(V * k) to build the lattice for k neighbors per side. Each rewiring
    ///   takes O(V) time in the worst case, assuming constant-time graph and set operations.
    public struct WattsStrogatz<
        Graph: MutableGraph
    >: Sendable where Graph.VertexDescriptor: Hashable {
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
            var joined: Set<Pair<Int, Int>> = []
            var degrees = Array(repeating: 0, count: vertexCount)
            for i in 0 ..< vertexCount {
                for j in stride(from: 1, through: k, by: 1) {
                    let targetIndex = (i + j) % vertexCount
                    // On a ring of at most 2k vertices, offsets wrap onto the vertex itself or onto a joined pair.
                    let pair = Self.joinedPair(i, targetIndex)
                    guard targetIndex != i, joined.insert(pair).inserted else { continue }
                    let source = vertices[i]
                    let target = vertices[targetIndex]
                    if let edgeDescriptor = graph.addEdge(from: source, to: target) {
                        observation?.receive(.ringEdgeCreated(source: source, destination: target))
                        initialEdges.append((edgeDescriptor: edgeDescriptor, source: i, target: targetIndex))
                        degrees[i] += 1
                        degrees[targetIndex] += 1
                    } else {
                        // A later offset may offer the same pair in the opposite direction.
                        joined.remove(pair)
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
                        let t = Self.unjoinedVertex(
                            from: s,
                            vertexCount: vertexCount,
                            available: vertexCount - 1 - degrees[s],
                            joined: joined,
                            using: &generator
                        )
                        // A refused replacement cannot be rolled back by assuming the graph
                        // will accept the old edge a second time.
                        guard graph.addEdge(from: source, to: vertices[t]) != nil else {
                            observation?.receive(
                                .rewiringSkipped(source: source, destination: oldTarget, reason: "The graph refused the new edge")
                            )
                            continue
                        }
                        graph.remove(edge: initialEdge.edgeDescriptor)
                        joined.remove(Self.joinedPair(s, initialEdge.target))
                        joined.insert(Self.joinedPair(s, t))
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

        // Both directions of a ring edge occupy the same pair of vertex positions.
        @inlinable
        static func joinedPair(_ a: Int, _ b: Int) -> Pair<Int, Int> {
            Pair(min(a, b), max(a, b))
        }

        @usableFromInline
        static func unjoinedVertex<RNG: RandomNumberGenerator>(
            from source: Int,
            vertexCount: Int,
            available: Int,
            joined: Set<Pair<Int, Int>>,
            using generator: inout RNG
        ) -> Int {
            func eligible(_ target: Int) -> Bool {
                target != source && !joined.contains(joinedPair(source, target))
            }

            // Preserve the usual random stream on sparse rings. After repeated misses,
            // draw a uniform rank among eligible vertices instead of retrying indefinitely.
            for _ in 0 ..< max(16, vertexCount) {
                let target = Int.random(in: 0 ..< vertexCount, using: &generator)
                if eligible(target) { return target }
            }
            var rank = Int.random(in: 0 ..< available, using: &generator)
            for target in 0 ..< vertexCount where eligible(target) {
                if rank == 0 { return target }
                rank -= 1
            }
            preconditionFailure("The ring degree disagrees with its joined pairs")
        }
    }

#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
#endif
extension WattsStrogatz {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor

    /// An event emitted while generating a Watts-Strogatz graph.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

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
}

#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
#endif
extension WattsStrogatz.Event: Sendable where Graph.VertexDescriptor: Sendable {}
