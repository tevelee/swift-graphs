#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Eigenvector centrality algorithm implementation.
    ///
    /// Eigenvector centrality measures a vertex's importance based on the importance
    /// of its neighbors. A vertex is important if it's connected to other important vertices.
    /// This creates a recursive definition of importance.
    ///
    /// The algorithm uses power iteration to converge to the principal eigenvector of
    /// the adjacency matrix. Vertices with no incoming edges (isolated vertices) have
    /// an eigenvector centrality of 0.
    ///
    /// - Complexity: O(k × (V + E)) where k is the number of iterations until convergence
    public struct EigenvectorCentralityAlgorithm<Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph>: CentralityAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Event = EigenvectorCentrality<Graph>.Event

        /// The maximum number of iterations.
        ///
        /// The algorithm will stop after this many iterations even if convergence hasn't been reached.
        public let maxIterations: Int

        /// The convergence threshold.
        ///
        /// The algorithm stops when the maximum change in centrality between iterations is less than this value.
        public let tolerance: Double

        @usableFromInline var strength: CostDefinition<Graph, Double>?

        /// Weights each incidence by its strength. Values must be finite and nonnegative.
        /// Zero-strength links contribute nothing. A later call replaces the definition.
        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self {
            var copy = self
            copy.strength = strength
            return copy
        }

        /// Sets the convergence tolerance without changing the iteration limit.
        public func converging(to tolerance: Double) -> Self {
            var copy = Self(maxIterations: maxIterations, tolerance: tolerance)
            copy.strength = strength
            return copy
        }

        /// Creates a new eigenvector centrality algorithm.
        ///
        /// - Parameters:
        ///   - maxIterations: Maximum number of iterations (default: 100). Nonpositive limits run zero iterations.
        ///   - tolerance: Convergence threshold (default: 1e-6)
        @inlinable
        public init(maxIterations: Int = 100, tolerance: Double = 1e-6) {
            self.maxIterations = maxIterations
            self.tolerance = tolerance
        }

        @inlinable
        public func centrality(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CentralityResult<Graph.VertexDescriptor> {
            var eigenvector = EigenvectorCentrality(on: graph, maxIterations: maxIterations, tolerance: tolerance)
            eigenvector.strength = strength
            return eigenvector.compute(observation: observation)
        }
    }

    /// Eigenvector centrality computation implementation using power iteration.
    public struct EigenvectorCentrality<Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph> where Graph.VertexDescriptor: Hashable {
        /// A completed power-iteration step.
        public struct IterationSnapshot {
            /// The zero-based iteration index.
            public let iteration: Int
            /// Centrality values produced by the iteration.
            public let values: [Graph.VertexDescriptor: Double]

            /// Creates an iteration snapshot.
            @inlinable
            public init(iteration: Int, values: [Graph.VertexDescriptor: Double]) {
                self.iteration = iteration
                self.values = values
            }
        }

        /// An event emitted while eigenvector centrality is computed.
        public enum Event {
            /// An iteration is about to start. The first start precedes incoming link and strength reads.
            case iterationStarted(Int)
            /// An iteration completed with new values.
            case iterationFinished(IterationSnapshot)
            /// The computation converged.
            case converged(IterationSnapshot)
        }

        /// Typed selectors for eigenvector-centrality events.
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

        @usableFromInline
        let graph: Graph
        @usableFromInline var strength: CostDefinition<Graph, Double>?
        @usableFromInline
        let maxIterations: Int
        @usableFromInline
        let tolerance: Double

        @inlinable
        public init(on graph: Graph, maxIterations: Int, tolerance: Double) {
            self.graph = graph
            self.maxIterations = maxIterations
            self.tolerance = tolerance
        }

        /// Cache positive incoming strengths once, keeping parallel incidences separate.
        @inlinable
        func incomingRows(_ vertices: [Graph.VertexDescriptor]) -> (rows: CentralityRows, weights: [Double], safeSteps: Int)? {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return nil }
            guard let strength else {
                return (CentralityRows(graph.reversed(), vertices: vertices), [], .max)
            }
            let indices = VertexOrdering(orderedVertices: vertices).vertexPositions
            var offsets = [0]
            var neighbors: [Int] = []
            var weights: [Double] = []
            var smallest = Double.infinity
            var largest = 0.0
            for vertex in vertices {
                guard !cancellation.hasRunOut else { return nil }
                for edge in graph.incomingEdges(of: vertex) {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let source = graph.source(of: edge), let index = indices[source] else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    let value = strength.strength(of: edge, in: graph)
                    guard !cancellation.hasRunOut else { return nil }
                    guard value > 0 else { continue }
                    neighbors.append(index)
                    weights.append(value)
                    smallest = min(smallest, value)
                    largest = max(largest, value)
                }
                offsets.append(neighbors.count)
            }
            let rows = CentralityRows(offsets: offsets, neighbors: neighbors)
            guard largest > 0 else { return (rows, weights, .max) }

            // Supported scores start at one and can at most halve with each shift.
            // Every spare exponent bit buys another step with normal products.
            let headroom = (smallest / largest).exponent - Double.leastNormalMagnitude.exponent
            guard headroom >= 0 else { return (rows, weights, 0) }
            for i in weights.indices {
                guard !cancellation.hasRunOut else { return nil }
                weights[i] /= largest
            }
            return (rows, weights, headroom + 1)
        }

        @inlinable
        public func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            let interrupted = CentralityResult<Graph.VertexDescriptor>(values: [:])
            guard !cancellation.hasRunOut else { return interrupted }
            let vertices = Array(graph.vertices())
            guard !cancellation.hasRunOut else { return interrupted }
            var scores = Array(repeating: 1.0, count: vertices.count)
            func values(_ vector: [Double]) -> [Graph.VertexDescriptor: Double] {
                Dictionary(uniqueKeysWithValues: zip(vertices, vector))
            }
            guard vertices.count > 1, maxIterations > 0 else { return CentralityResult(values: values(scores)) }
            observation?.receive(.iterationStarted(0))
            guard let (rows, weights, safeSteps) = incomingRows(vertices), !cancellation.hasRunOut else { return interrupted }
            var next = Array(repeating: 0.0, count: vertices.count)
            var supported = Array(repeating: false, count: maxIterations > safeSteps ? vertices.count : 0)
            func advance(rescale: Bool) -> Double? {
                var scale = 0.0
                if rescale {
                    guard let maximum = rows.scaledProduct(weights: weights, scores: scores, into: &next, supported: &supported, cancellation: cancellation)
                    else { return nil }
                    scale = maximum
                } else {
                    for i in vertices.indices {
                        guard !cancellation.hasRunOut else { return nil }
                        var sum = 0.0
                        for j in rows.offsets[i] ..< rows.offsets[i + 1] {
                            guard !cancellation.hasRunOut else { return nil }
                            let score = scores[rows.neighbors[j]]
                            sum += weights.isEmpty ? score : score * weights[j]
                        }
                        next[i] = sum
                        scale = max(scale, sum)
                    }
                }

                // Shift the scaled product to prevent oscillation on bipartite graphs.
                // Unsupported vertices stay at zero so acyclic components drop out.
                guard !cancellation.hasRunOut else { return nil }
                if scale > 0 {
                    var maximum = 0.0
                    for i in next.indices where rescale ? supported[i] : next[i] > 0 {
                        next[i] = next[i] / scale + scores[i]
                        maximum = max(maximum, next[i])
                    }
                    guard !cancellation.hasRunOut else { return nil }
                    for i in next.indices { next[i] /= maximum }
                }

                guard !cancellation.hasRunOut else { return nil }
                var maxDiff = 0.0
                for i in next.indices { maxDiff = max(maxDiff, abs(next[i] - scores[i])) }
                return maxDiff
            }

            for iteration in 0 ..< maxIterations {
                guard !cancellation.hasRunOut else { return interrupted }
                if iteration > 0 { observation?.receive(.iterationStarted(iteration)) }
                guard let maxDiff = advance(rescale: iteration >= safeSteps), !cancellation.hasRunOut else { return interrupted }
                swap(&scores, &next)
                let converged = maxDiff < tolerance
                if let observation {
                    let snapshot = IterationSnapshot(iteration: iteration, values: values(scores))
                    guard !cancellation.hasRunOut else { return interrupted }
                    observation.receive(.iterationFinished(snapshot))
                    guard !cancellation.hasRunOut else { return interrupted }
                    if converged { observation.receive(.converged(snapshot)) }
                    guard !cancellation.hasRunOut else { return interrupted }
                    if converged || iteration == maxIterations - 1 { return CentralityResult(values: snapshot.values) }
                }
                if converged { break }
            }
            return CentralityResult(values: values(scores))
        }
    }

    extension CentralityRows {
        /// Scale by the largest active product. The strongest link may have
        /// stopped contributing when its source lost all incoming support.
        @usableFromInline
        func scaledProduct(
            weights: [Double],
            scores: [Double],
            into next: inout [Double],
            supported: inout [Bool],
            cancellation: GraphCancellation
        ) -> Double? {
            var exponent = Int.min
            for j in weights.indices {
                guard !cancellation.hasRunOut else { return nil }
                let score = scores[neighbors[j]]
                if score > 0 { exponent = max(exponent, score.exponent + weights[j].exponent) }
            }
            var maximum = 0.0
            for i in next.indices {
                guard !cancellation.hasRunOut else { return nil }
                var sum = 0.0
                supported[i] = false
                for j in offsets[i] ..< offsets[i + 1] {
                    guard !cancellation.hasRunOut else { return nil }
                    let score = scores[neighbors[j]]
                    guard score > 0 else { continue }
                    // A positive product still supports the shift even if it rounds to zero.
                    supported[i] = true
                    let weight = weights[j]
                    sum += Double(
                        sign: .plus,
                        exponent: score.exponent + weight.exponent - exponent,
                        significand: score.significand * weight.significand
                    )
                }
                next[i] = sum
                maximum = max(maximum, sum)
            }
            return maximum
        }
    }
#endif
