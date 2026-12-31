#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Eigenvector centrality algorithm implementation.
    ///
    /// Eigenvector centrality measures a vertex's importance based on the importance
    /// of its neighbors. A vertex is important if it's connected to other important vertices.
    /// This creates a recursive definition of importance.
    ///
    /// The algorithm uses power iteration to converge to the principal eigenvector of
    /// the adjacency matrix. The first iteration caches incoming links. If the graph
    /// only provides outgoing edges, it builds the incoming rows from one scan of
    /// each listed vertex's outgoing edges. Subsequent iterations reuse the rows.
    ///
    /// - Complexity: O(k × (V + E)) where k is the number of iterations until convergence
    public struct EigenvectorCentrality<Graph: IncidenceGraph & VertexListGraph>: CentralityAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// The maximum number of iterations.
        ///
        /// The algorithm will stop after this many iterations even if convergence hasn't been reached.
        public let maxIterations: Int

        /// The convergence threshold.
        ///
        /// The algorithm converges when the same vertices retain positive scores
        /// and the maximum change in score is less than this value.
        public let tolerance: Double

        @usableFromInline var strength: CostDefinition<Graph, Double>?

        /// Weights each incidence by its strength. Values must be finite and nonnegative.
        /// Zero-strength links contribute nothing. A later call replaces the definition.
        @inlinable
        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self {
            var copy = self
            copy.strength = strength
            return copy
        }

        /// Sets the convergence tolerance without changing the iteration limit.
        @inlinable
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
            guard !graph.hasRunOut else { return .incomplete }
            var eigenvector = EigenvectorCentralityRun(on: graph, maxIterations: maxIterations, tolerance: tolerance)
            eigenvector.strength = strength
            return eigenvector.compute(observation: observation)
        }
    }

    extension EigenvectorCentrality {
        /// A completed power-iteration step.
        public struct IterationSnapshot {
            /// The zero-based iteration index.
            public let iteration: Int
            /// Centrality values produced by the iteration.
            public let values: [Graph.VertexDescriptor: Double]

            /// Creates an iteration snapshot.
            @inlinable
            init(iteration: Int, values: [Graph.VertexDescriptor: Double]) {
                self.iteration = iteration
                self.values = values
            }
        }

        /// An event emitted while eigenvector centrality is computed.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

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
    }

    extension EigenvectorCentrality.IterationSnapshot: Sendable where Graph.VertexDescriptor: Sendable {}
    extension EigenvectorCentrality.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    @usableFromInline
    typealias EigenvectorRows = (rows: CentralityRows, weights: [Double], safeSteps: Int)

    // Preserve native incoming rows even when the caller only requires outgoing edges.
    @usableFromInline
    protocol NativeEigenvectorInput {
        func nativeRows() -> EigenvectorRows?
    }

    extension EigenvectorCentralityRun: NativeEigenvectorInput where Graph: BidirectionalGraph {
        @inlinable
        func nativeRows() -> EigenvectorRows? {
            incomingRows(in: graph)
        }
    }

    /// One run of ``EigenvectorCentrality`` over a graph.
    @usableFromInline
    struct EigenvectorCentralityRun<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        @usableFromInline typealias IterationSnapshot = EigenvectorCentrality<Graph>.IterationSnapshot
        @usableFromInline typealias Event = EigenvectorCentrality<Graph>.Event

        @usableFromInline
        let graph: Graph
        @usableFromInline let index: DescriptorIndex<Graph.VertexDescriptor>
        @usableFromInline var strength: CostDefinition<Graph, Double>?
        @usableFromInline
        let maxIterations: Int
        @usableFromInline
        let tolerance: Double

        @inlinable
        init(on graph: Graph, maxIterations: Int, tolerance: Double) {
            self.graph = graph
            index = graph.vertexIndex()
            self.maxIterations = maxIterations
            self.tolerance = tolerance
        }

        @inlinable
        func incomingRows() -> EigenvectorRows? {
            if let native = self as? any NativeEigenvectorInput { return native.nativeRows() }
            // The listing can be single-pass. The index already has each vertex exactly once.
            return incomingRows(in: graph.indexingIncomingEdges(from: index.descriptors))
        }

        /// Cache positive incoming strengths once, keeping parallel incidences separate.
        @inlinable
        func incomingRows(in input: some BidirectionalGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor>) -> EigenvectorRows? {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return nil }
            guard let strength else {
                return (CentralityRows(input.reversed(), index: index), [], 1 - Double.leastNormalMagnitude.exponent)
            }
            var offsets = [0]
            offsets.reserveCapacity(index.descriptors.count + 1)
            var neighbors: [Int] = []
            var weights: [Double] = []
            var smallest = Double.infinity
            var largest = 0.0
            for vertex in index.descriptors {
                guard !cancellation.hasRunOut else { return nil }
                for edge in input.incomingEdges(of: vertex) {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let source = graph.source(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    guard let position = index[source] else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    let value = strength.strength(of: edge, in: graph)
                    guard !cancellation.hasRunOut else { return nil }
                    guard value > 0 else { continue }
                    // Equal positive strengths all normalize to one. Materialize
                    // the earlier weights only when a distinct strength appears.
                    if weights.isEmpty, largest > 0, value != largest {
                        weights = Array(repeating: largest, count: neighbors.count)
                    }
                    if !weights.isEmpty { weights.append(value) }
                    neighbors.append(position)
                    smallest = min(smallest, value)
                    largest = max(largest, value)
                }
                offsets.append(neighbors.count)
            }
            let rows = CentralityRows(offsets: offsets, neighbors: neighbors)
            guard largest > 0 else { return (rows, weights, .max) }
            if weights.isEmpty { return (rows, [], 1 - Double.leastNormalMagnitude.exponent) }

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
        func compute(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CentralityResult<Graph.VertexDescriptor> {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return .incomplete }
            let vertices = index.descriptors
            guard !cancellation.hasRunOut else { return .incomplete }
            var scores = Array(repeating: 1.0, count: vertices.count)
            guard vertices.count > 1, maxIterations > 0 else { return index.centralityResult(scores, cancellation: cancellation) }
            observation?.receive(.iterationStarted(0))
            guard let (rows, weights, safeSteps) = incomingRows(), !cancellation.hasRunOut else { return .incomplete }
            var next = Array(repeating: 0.0, count: vertices.count)
            var power = EigenvectorIteration(safeSteps: safeSteps)
            for iteration in 0 ..< maxIterations {
                guard !cancellation.hasRunOut else { return .incomplete }
                if iteration > 0 { observation?.receive(.iterationStarted(iteration)) }
                guard
                    power.advance(
                        rows: rows,
                        weights: weights,
                        scores: scores,
                        into: &next,
                        cancellation: cancellation
                    ), !cancellation.hasRunOut
                else { return .incomplete }
                var maxDiff = 0.0
                for i in next.indices { maxDiff = max(maxDiff, abs(next[i] - scores[i])) }
                guard !cancellation.hasRunOut else { return .incomplete }
                let converged = maxDiff < tolerance && power.hasStableSupport(scores, next)
                swap(&scores, &next)
                if let observation {
                    guard let values = index.centralityValues(scores, cancellation: cancellation) else { return .incomplete }
                    let snapshot = IterationSnapshot(iteration: iteration, values: values)
                    observation.receive(.iterationFinished(snapshot))
                    guard !cancellation.hasRunOut else { return .incomplete }
                    if converged { observation.receive(.converged(snapshot)) }
                    guard !cancellation.hasRunOut else { return .incomplete }
                    if converged || iteration == maxIterations - 1 { return CentralityResult(values: snapshot.values, vertices: vertices) }
                }
                if converged { break }
            }
            return index.centralityResult(scores, cancellation: cancellation)
        }
    }

    /// Keep the same shifted iteration for ordinary and extended exponents.
    private protocol EigenvectorScore: Comparable {
        static var zero: Self { get }
        static func += (lhs: inout Self, rhs: Self)
        static func * (lhs: Self, rhs: Double) -> Self
        static func /= (lhs: inout Self, rhs: Self)
    }

    extension Double: EigenvectorScore {}

    /// Nonnegative scores can fall below Double's range and later dominate
    /// when a stronger component loses its last incoming incidence.
    private struct ExtendedScore: EigenvectorScore {
        static let zero = Self(0)
        let significand: Double
        let exponent: Int

        init(_ value: Double, shiftedBy shift: Int = 0) {
            significand = value.significand
            exponent = value == 0 ? .min : value.exponent + shift
        }

        var value: Double {
            self == .zero ? 0 : Double(sign: .plus, exponent: exponent, significand: significand)
        }

        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.exponent == rhs.exponent ? lhs.significand < rhs.significand : lhs.exponent < rhs.exponent
        }

        static func += (lhs: inout Self, rhs: Self) {
            guard rhs != .zero else { return }
            if lhs == .zero {
                lhs = rhs
                return
            }
            let scale = max(lhs.exponent, rhs.exponent)
            lhs = Self(lhs.scaled(to: scale) + rhs.scaled(to: scale), shiftedBy: scale)
        }

        private func scaled(to scale: Int) -> Double {
            exponent == scale ? significand : Double(sign: .plus, exponent: exponent - scale, significand: significand)
        }

        static func * (lhs: Self, rhs: Double) -> Self {
            // Incoming rows only store positive strengths.
            guard lhs != .zero else { return .zero }
            return Self(lhs.significand * rhs.significand, shiftedBy: lhs.exponent + rhs.exponent)
        }

        static func /= (lhs: inout Self, rhs: Self) {
            guard lhs != .zero else { return }
            lhs = Self(lhs.significand / rhs.significand, shiftedBy: lhs.exponent - rhs.exponent)
        }
    }

    @usableFromInline
    struct EigenvectorIteration {
        private let safeSteps: Int
        private var remaining: Int
        private var current: [ExtendedScore] = []
        private var buffer: [ExtendedScore] = []

        @usableFromInline
        init(safeSteps: Int) {
            self.safeSteps = safeSteps
            remaining = safeSteps
        }

        // A tiny score falling to zero can remove a large downstream contribution
        // on the next step. Check which scores are positive before rounding for snapshots.
        @usableFromInline
        func hasStableSupport(_ scores: [Double], _ next: [Double]) -> Bool {
            if current.isEmpty {
                return zip(scores, next).allSatisfy { ($0 == 0) == ($1 == 0) }
            }
            return zip(buffer, current).allSatisfy { ($0 == .zero) == ($1 == .zero) }
        }

        @usableFromInline
        mutating func advance(
            rows: CentralityRows,
            weights: [Double],
            scores: [Double],
            into next: inout [Double],
            cancellation: GraphCancellation
        ) -> Bool {
            // The bound assumes every step halved the smallest score. Check
            // the actual scores before widening a long but well-scaled run.
            if remaining == 0, current.isEmpty, safeSteps > 0 {
                let smallest = scores.lazy.filter { $0 > 0 }.min() ?? 1
                remaining = safeSteps + smallest.exponent
            }
            if remaining > 0 {
                remaining -= 1
                return Self.step(rows, weights, scores, &next, cancellation)
            }
            // Widen once. Only round for snapshots, convergence and the result.
            if current.isEmpty {
                current = scores.map { ExtendedScore($0) }
                buffer = Array(repeating: .zero, count: scores.count)
            }
            guard Self.step(rows, weights, current, &buffer, cancellation) else { return false }
            swap(&current, &buffer)
            for i in next.indices { next[i] = current[i].value }
            return true
        }

        private static func step<Score: EigenvectorScore>(
            _ rows: CentralityRows,
            _ weights: [Double],
            _ scores: [Score],
            _ next: inout [Score],
            _ cancellation: GraphCancellation
        ) -> Bool {
            var scale = Score.zero
            for i in scores.indices {
                guard !cancellation.hasRunOut else { return false }
                var sum = Score.zero
                for j in rows.offsets[i] ..< rows.offsets[i + 1] {
                    guard !cancellation.hasRunOut else { return false }
                    let score = scores[rows.neighbors[j]]
                    sum += weights.isEmpty ? score : score * weights[j]
                }
                next[i] = sum
                scale = max(scale, sum)
            }

            // Shift the scaled product to prevent oscillation on bipartite graphs.
            // Unsupported vertices stay at zero so acyclic components drop out.
            guard !cancellation.hasRunOut else { return false }
            if scale > .zero {
                var maximum = Score.zero
                for i in next.indices where next[i] > .zero {
                    next[i] /= scale
                    next[i] += scores[i]
                    maximum = max(maximum, next[i])
                }
                guard !cancellation.hasRunOut else { return false }
                for i in next.indices { next[i] /= maximum }
            }
            return !cancellation.hasRunOut
        }
    }
#endif
