#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    // Graph access specializes at the call site. The numeric rows are the
    // same for every graph, so their implementation stays in the library.
    @usableFromInline
    struct WeightedPageRankLinks {
        @usableFromInline var offsets = [0]
        @usableFromInline var destinations: [Int] = []
        @usableFromInline var probabilities: [Double] = []
        private var largest = 0.0

        @usableFromInline
        init(vertexCount: Int) {
            offsets.reserveCapacity(vertexCount + 1)
        }

        @usableFromInline
        mutating func append(_ destination: Int, strength: Double) {
            guard strength > 0 else { return }
            destinations.append(destination)
            probabilities.append(strength)
            largest = max(largest, strength)
        }

        @usableFromInline
        mutating func finishRow() {
            let row = offsets[offsets.count - 1] ..< probabilities.count
            offsets.append(probabilities.count)
            guard !row.isEmpty else { return }
            // Scale before summing, even when two finite strengths would overflow.
            var sum = 0.0
            for i in row {
                probabilities[i] /= largest
                sum += probabilities[i]
            }
            for i in row { probabilities[i] /= sum }
            largest = 0
        }
    }

    /// PageRank centrality algorithm implementation.
    ///
    /// PageRank measures the importance of vertices based on the structure of incoming links.
    /// It's particularly useful for directed graphs like web graphs, where links represent
    /// endorsements or citations.
    ///
    /// The algorithm uses an iterative approach where each vertex's importance is computed
    /// based on the importance of vertices linking to it. Vertices with no outgoing edges
    /// (dangling nodes) redistribute their rank uniformly to all vertices.
    ///
    /// - Complexity: O(k × (V + E)) where k is the number of iterations until convergence
    public struct PageRank<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm
    where Graph.VertexDescriptor: Hashable {
        @usableFromInline var strength: CostDefinition<Graph, Double>?

        /// Weights each incidence by its strength. Values must be finite and nonnegative.
        /// Zero-strength links contribute nothing. A later call replaces the definition.
        @inlinable
        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self {
            var copy = self
            copy.strength = strength
            return copy
        }

        /// The damping factor (typically 0.85).
        ///
        /// The damping factor represents the probability that a random surfer will continue
        /// following links rather than jumping to a random vertex. Higher values (closer to 1.0)
        /// give more weight to the link structure, while lower values give more weight to
        /// random jumps.
        public let dampingFactor: Double

        /// The maximum number of iterations.
        ///
        /// The algorithm will stop after this many iterations even if convergence hasn't been reached.
        public let maxIterations: Int

        /// The convergence threshold.
        ///
        /// The algorithm stops when the maximum change in rank between iterations is less than this value.
        public let tolerance: Double

        /// Creates a new PageRank algorithm.
        ///
        /// - Parameters:
        ///   - dampingFactor: The damping factor (default: 0.85)
        ///   - maxIterations: Maximum number of iterations (default: 100)
        ///   - tolerance: Convergence threshold (default: 1e-6)
        @inlinable
        public init(dampingFactor: Double = 0.85, maxIterations: Int = 100, tolerance: Double = 1e-6) {
            self.dampingFactor = dampingFactor
            self.maxIterations = maxIterations
            self.tolerance = tolerance
        }

        @inlinable
        public func centrality(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CentralityResult<Graph.VertexDescriptor> {
            computation(on: graph).compute(observation: observation)
        }

        @inlinable
        func computation(on graph: Graph) -> PageRankCentralityRun<Graph> {
            var computation = PageRankCentralityRun(on: graph, dampingFactor: dampingFactor, maxIterations: maxIterations, tolerance: tolerance)
            computation.strength = strength
            return computation
        }
    }

    extension PageRank {
        /// A completed PageRank iteration.
        public struct IterationSnapshot {
            /// The zero-based iteration index.
            public let iteration: Int
            /// Rank values produced by the iteration.
            public let values: [Graph.VertexDescriptor: Double]

            /// Creates an iteration snapshot.
            @inlinable
            init(iteration: Int, values: [Graph.VertexDescriptor: Double]) {
                self.iteration = iteration
                self.values = values
            }
        }

        /// An event emitted while PageRank is computed.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// An iteration is about to start.
            case iterationStarted(Int)
            /// An iteration completed with new ranks.
            case iterationFinished(IterationSnapshot)
            /// The computation converged.
            case converged(IterationSnapshot)
        }

        /// Typed selectors for PageRank events.
        public enum EventCases {
            /// Selects iteration starts.
            public static var iterationStarted: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .iterationStarted(let iteration) = $0 else { return nil }
                    return iteration
                }
            }

            /// Selects completed iterations.
            public static var iterationFinished: AlgorithmEventCase<Event, IterationSnapshot> {
                .init {
                    guard case .iterationFinished(let snapshot) = $0 else { return nil }
                    return snapshot
                }
            }

            /// Selects convergence.
            public static var converged: AlgorithmEventCase<Event, IterationSnapshot> {
                .init {
                    guard case .converged(let snapshot) = $0 else { return nil }
                    return snapshot
                }
            }
        }
    }

    extension PageRank.IterationSnapshot: Sendable where Graph.VertexDescriptor: Sendable {}
    extension PageRank.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    /// One run of ``PageRank`` over a graph.
    @usableFromInline
    struct PageRankCentralityRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias IterationSnapshot = PageRank<Graph>.IterationSnapshot
        @usableFromInline typealias Event = PageRank<Graph>.Event

        @usableFromInline
        let graph: Graph
        @usableFromInline var strength: CostDefinition<Graph, Double>?
        @usableFromInline
        let dampingFactor: Double
        @usableFromInline
        let maxIterations: Int
        @usableFromInline
        let tolerance: Double

        @inlinable
        init(on graph: Graph, dampingFactor: Double, maxIterations: Int, tolerance: Double) {
            self.graph = graph
            self.dampingFactor = dampingFactor
            self.maxIterations = maxIterations
            self.tolerance = tolerance
        }

        @inlinable
        func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let index = graph.vertexIndex()
            var scores = DictionaryPropertyMap<Graph.VertexDescriptor, Double>(
                Dictionary(minimumCapacity: index.descriptors.count),
                defaultValue: 0
            )
            _ = compute(index: index, storingIn: &scores, observation: observation)
            guard !graph.hasRunOut else { return .incomplete }
            return CentralityResult(values: scores.values, vertices: index.descriptors)
        }

        /// Writes raw PageRank probabilities for the graph’s vertices using uniform random jumps.
        @inlinable
        func compute(
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> PageRankConvergence {
            compute(index: graph.vertexIndex(), storingIn: &scores, observation: observation)
        }

        @inlinable
        func compute(
            index: DescriptorIndex<Graph.VertexDescriptor>,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) -> PageRankConvergence {
            let vertices = index.descriptors
            let weight = vertices.isEmpty ? 0 : 1 / Double(vertices.count)
            return compute(
                index: index,
                distribution: Array(repeating: weight, count: vertices.count),
                storingIn: &scores,
                observation: observation
            )
        }

        @inlinable
        func indexedLinks(_ index: DescriptorIndex<Graph.VertexDescriptor>) -> (offsets: [Int], destinations: [Int], probabilities: [Double])? {
            let cancellation = GraphCancellation(Graph.self)
            guard let strength else {
                let rows = CentralityRows(graph, index: index)
                guard !cancellation.hasRunOut else { return nil }
                return (rows.offsets, rows.neighbors, [])
            }
            // Index links once. Each parallel link carries its own share of the source's rank.
            var links = WeightedPageRankLinks(vertexCount: index.descriptors.count)
            for vertex in index.descriptors {
                guard !cancellation.hasRunOut else { return nil }
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let neighbor = graph.destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    guard let i = index[neighbor] else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    links.append(i, strength: strength.strength(of: edge, in: graph))
                }
                guard !cancellation.hasRunOut else { return nil }
                links.finishRow()
            }
            return (links.offsets, links.destinations, links.probabilities)
        }

        @inlinable
        func compute(
            index: DescriptorIndex<Graph.VertexDescriptor>,
            distribution: [Double],
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) -> PageRankConvergence {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .init(iterations: 0, converged: false) }
            let vertices = index.descriptors
            var rank = distribution
            defer {
                for (vertex, value) in zip(vertices, rank) {
                    guard !cancellation.hasRunOut else { break }
                    scores[vertex] = value
                }
            }
            guard vertices.count > 1 else { return .init(iterations: 0, converged: true) }
            guard maxIterations > 0 else { return .init(iterations: 0, converged: false) }
            guard let links = indexedLinks(index) else { return .init(iterations: 0, converged: false) }
            return iterate(index: index, links: links, distribution: distribution, rank: &rank, observation: observation)
        }

        @usableFromInline
        func iterate(
            index: DescriptorIndex<Graph.VertexDescriptor>,
            links: (offsets: [Int], destinations: [Int], probabilities: [Double]),
            distribution: [Double],
            rank: inout [Double],
            observation: AlgorithmObservation<Event>?
        ) -> PageRankConvergence {
            let cancellation = GraphCancellation(Graph.self)
            let (offsets, destinations, probabilities) = links
            var next = Array(repeating: 0.0, count: rank.count)
            // Only swap in a complete iteration. Observers see the resulting scores.
            func advance() -> Double? {
                guard !cancellation.hasRunOut else { return nil }
                var dangling = 0.0
                for i in rank.indices where offsets[i] == offsets[i + 1] { dangling += rank[i] }
                let restart = 1 - dampingFactor + dampingFactor * dangling
                for i in rank.indices { next[i] = restart * distribution[i] }
                guard !cancellation.hasRunOut else { return nil }
                for i in rank.indices {
                    let links = offsets[i] ..< offsets[i + 1]
                    guard !links.isEmpty else { continue }
                    let mass = dampingFactor * rank[i]
                    if strength == nil {
                        let share = mass / Double(links.count)
                        for link in links { next[destinations[link]] += share }
                    } else {
                        for link in links { next[destinations[link]] += mass * probabilities[link] }
                    }
                }
                guard !cancellation.hasRunOut else { return nil }
                var change = 0.0
                for i in rank.indices { change = max(change, abs(next[i] - rank[i])) }
                swap(&rank, &next)
                return change
            }

            for iteration in 0 ..< maxIterations {
                guard !cancellation.hasRunOut else { return .init(iterations: iteration, converged: false) }
                observation?.receive(.iterationStarted(iteration))
                guard let change = advance() else { return .init(iterations: iteration, converged: false) }
                let converged = change < tolerance
                if let observation {
                    guard let values = index.centralityValues(rank, cancellation: cancellation) else {
                        return .init(iterations: iteration + 1, converged: false)
                    }
                    let snapshot = IterationSnapshot(iteration: iteration, values: values)
                    observation.receive(.iterationFinished(snapshot))
                    if converged && !cancellation.hasRunOut { observation.receive(.converged(snapshot)) }
                }
                if converged { return .init(iterations: iteration + 1, converged: true) }
            }
            return .init(iterations: maxIterations, converged: false)
        }
    }
#endif
