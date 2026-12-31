#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    /// Erdos-Renyi random graph generation algorithm.
    ///
    /// This algorithm generates random graphs where each possible edge is included
    /// with a fixed probability p, independently of other edges.
    ///
    /// The algorithm draws how many pairs to pass over until the next edge, so a sparse graph takes few random numbers.
    ///
    /// - Complexity: O(V + E log V) where V counts vertices and E counts attempted edge insertions. O(V²) if each pair
    ///   has its own probability or the events are observed, because each pair is then examined.
    public struct ErdosRenyi<
        Graph: MutableGraph
    > where Graph.VertexDescriptor: Hashable {
        /// The result of the Erdos-Renyi algorithm.
        @usableFromInline
        struct Result {
            @usableFromInline
            let graph: Graph
            @usableFromInline
            let vertices: [Vertex]
            @usableFromInline
            let edges: [(Vertex, Vertex)]
            @usableFromInline
            let edgeProbability: Double
        }

        /// The probability of including each possible edge.
        @usableFromInline
        enum Probability {
            case uniform(Double)
            case pairwise((Vertex, Vertex) -> Double)
        }

        @usableFromInline
        let probability: Probability

        @inlinable
        init(probability: @escaping (Vertex, Vertex) -> Double) {
            self.probability = .pairwise { first, second in
                let chance = probability(first, second)
                precondition((0 ... 1).contains(chance), "Edge probability must be between zero and one")
                return chance
            }
        }

        /// Creates a new Erdos-Renyi algorithm.
        ///
        /// - Parameter edgeProbability: The probability of including each possible edge (0.0 to 1.0)
        @inlinable
        public init(edgeProbability: Double) {
            self.probability = .uniform(edgeProbability)
        }

        /// Appends a random Erdos-Renyi graph to an existing graph.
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
            var newVertices: [Vertex] = []
            for _ in 0 ..< vertexCount {
                let v = graph.addVertex()
                observation?.receive(.vertexAdded(v))
                newVertices.append(v)
            }

            switch probability {
                case .uniform(let chance):
                    appendEdges(among: newVertices, chance: chance, into: &graph, using: &generator, observation: observation)
                case .pairwise(let chance):
                    appendEdges(among: newVertices, chance: chance, into: &graph, using: &generator, observation: observation)
            }
        }

        // Every pair has the same chance, so one draw decides how many pairs in a row have no edge.
        @inlinable
        func appendEdges<RNG: RandomNumberGenerator>(
            among vertices: [Vertex],
            chance: Double,
            into graph: inout Graph,
            using generator: inout RNG,
            observation: AlgorithmObservation<Event>?
        ) {
            guard vertices.count > 1 else { return }
            let count = UInt64(vertices.count)
            let pairs = count.multipliedReportingOverflow(by: count - 1)
            let gaps = EdgeGaps(edgeProbability: chance, pairCount: pairs.overflow ? .max : pairs.partialValue / 2)
            var gap = gaps.next(using: &generator)
            for i in vertices.indices {
                var j = i + 1
                while j < vertices.count {
                    let next = j + Int(min(gap, UInt64(vertices.count - j)))
                    if let observation {
                        for passed in j ..< next {
                            observation.receive(.vertexPairExamined(vertices[i], vertices[passed]))
                            observation.receive(.edgeSkipped(source: vertices[i], destination: vertices[passed], reason: "Probability check failed"))
                        }
                    }
                    gap -= UInt64(next - j)
                    guard next < vertices.count else { break }
                    observation?.receive(.vertexPairExamined(vertices[i], vertices[next]))
                    addEdge(from: vertices[i], to: vertices[next], into: &graph, observation: observation)
                    gap = gaps.next(using: &generator)
                    j = next + 1
                }
            }
        }

        @inlinable
        func appendEdges<RNG: RandomNumberGenerator>(
            among vertices: [Vertex],
            chance: (Vertex, Vertex) -> Double,
            into graph: inout Graph,
            using generator: inout RNG,
            observation: AlgorithmObservation<Event>?
        ) {
            for i in vertices.indices {
                for j in (i + 1) ..< vertices.count {
                    observation?.receive(.vertexPairExamined(vertices[i], vertices[j]))
                    let chance = chance(vertices[i], vertices[j])
                    if Double.random(in: 0 ..< 1, using: &generator) < chance {
                        addEdge(from: vertices[i], to: vertices[j], into: &graph, observation: observation)
                    } else {
                        observation?.receive(.edgeSkipped(source: vertices[i], destination: vertices[j], reason: "Probability check failed"))
                    }
                }
            }
        }

        @inlinable
        func addEdge(from source: Vertex, to destination: Vertex, into graph: inout Graph, observation: AlgorithmObservation<Event>?) {
            if graph.addEdge(from: source, to: destination) != nil {
                observation?.receive(.edgeAdded(source: source, destination: destination))
            } else {
                observation?.receive(.edgeSkipped(source: source, destination: destination, reason: "Graph rejected edge"))
            }
        }
    }

    /// Draws how many pairs to pass over before the next edge, if every pair has the same chance of an edge.
    @usableFromInline
    struct EdgeGaps {
        /// Probabilities for blocks of 1, 2, 4, 8, … pairs.
        @usableFromInline
        var chances: [Double] = []

        @usableFromInline
        let usesHitProbability: Bool

        @inlinable
        init(edgeProbability: Double, pairCount: UInt64) {
            // Subtracting a tiny p from one can lose more than half its significant bits, or all of them.
            // In that range store the chance of at least one hit instead of the chance of no hits.
            let probability = min(max(0, edgeProbability), 1)
            usesHitProbability = probability > 0 && probability < Double.ulpOfOne.squareRoot()
            var chance = usesHitProbability ? probability : 1 - probability
            var remaining = pairCount
            while remaining > 0 {
                chances.append(chance)
                chance = usesHitProbability ? Self.hitProbability(chance, chance) : chance * chance
                remaining >>= 1
            }
        }

        /// A hit in either block occurs if the first hits, or if it misses and the second hits.
        @inlinable
        static func hitProbability(_ first: Double, _ second: Double) -> Double {
            first + (1 - first) * second
        }

        /// Returns a gap that ends at the next edge, or one at least as long as the pair count if no edge follows.
        @inlinable
        func next<RNG: RandomNumberGenerator>(using generator: inout RNG) -> UInt64 {
            // Use all 64 random bits for small probabilities. Double.random has only 53 bits of resolution near zero.
            if usesHitProbability {
                let draw = min(Double(generator.next()) * 0x1p-64, Double(1).nextDown)
                return gap(skipping: { draw >= $0 }, combined: Self.hitProbability)
            }
            let draw = Double.random(in: 0 ..< 1, using: &generator)
            return gap(skipping: { draw < $0 }, combined: *)
        }

        @inlinable
        func gap(skipping skipped: (Double) -> Bool, combined: (Double, Double) -> Double) -> UInt64 {
            var step = 0
            while step < chances.count, skipped(chances[step]) { step += 1 }
            guard step > 0 else { return 0 }
            // The longest gap that the draw allows starts with this power of two. Add the smaller ones that fit.
            var chance = chances[step - 1]
            var gap = UInt64(1) << (step - 1)
            for smaller in (0 ..< step - 1).reversed() {
                let extended = combined(chance, chances[smaller])
                if skipped(extended) {
                    chance = extended
                    gap += 1 << smaller
                }
            }
            return gap
        }
    }

#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
#endif
extension ErdosRenyi {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor

    /// An event emitted while generating an Erdos-Renyi graph.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A vertex was added.
        case vertexAdded(Vertex)
        /// An edge was added between two vertices.
        case edgeAdded(source: Vertex, destination: Vertex)
        /// A possible edge was skipped.
        case edgeSkipped(source: Vertex, destination: Vertex, reason: String)
        /// A possible edge is about to be considered.
        case vertexPairExamined(Vertex, Vertex)
    }

    /// Typed selectors for Erdos-Renyi events.
    public enum EventCases {
        /// Selects added vertices.
        public static var vertexAdded: AlgorithmEventCase<Event, Vertex> {
            .init {
                guard case .vertexAdded(let vertex) = $0 else { return nil }
                return vertex
            }
        }

        /// Selects added edges.
        public static var edgeAdded: AlgorithmEventCase<Event, (source: Vertex, destination: Vertex)> {
            .init {
                guard case .edgeAdded(let source, let destination) = $0 else { return nil }
                return (source, destination)
            }
        }

        /// Selects skipped edges.
        public static var edgeSkipped: AlgorithmEventCase<Event, (source: Vertex, destination: Vertex, reason: String)> {
            .init {
                guard case .edgeSkipped(let source, let destination, let reason) = $0 else { return nil }
                return (source, destination, reason)
            }
        }

        /// Selects examined vertex pairs.
        public static var vertexPairExamined: AlgorithmEventCase<Event, (Vertex, Vertex)> {
            .init {
                guard case .vertexPairExamined(let first, let second) = $0 else { return nil }
                return (first, second)
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
#endif
extension ErdosRenyi.Event: Sendable where Graph.VertexDescriptor: Sendable {}
