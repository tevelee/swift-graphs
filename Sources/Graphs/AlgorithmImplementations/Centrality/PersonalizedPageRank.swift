#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// A personalization map contained a negative or nonfinite weight, or gave every vertex zero weight.
    public enum PageRankError: Error, Equatable {
        /// A weight is negative or not finite, or no weight is positive.
        case invalidPersonalization
    }

    /// PageRank with caller-supplied weights for random jumps and redistribution at dead ends.
    public struct PersonalizedPageRank<Graph: IncidenceGraph & VertexListGraph, Weights: PropertyMap<Graph.VertexDescriptor, Double>>:
        PersonalizedPageRankAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Event = PageRankCentrality<Graph>.Event

        @usableFromInline let algorithm: PageRankCentrality<Graph>
        @usableFromInline let weights: Weights

        @inlinable
        init(algorithm: PageRankCentrality<Graph>, weights: Weights) {
            self.algorithm = algorithm
            self.weights = weights
        }

        /// Changes transition strengths while keeping the restart distribution.
        @inlinable
        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self {
            .init(algorithm: algorithm.weighted(by: strength), weights: weights)
        }

        /// Adjusts the stopping tolerance while retaining this personalization map.
        @inlinable
        public func converging(to tolerance: Double) -> Self {
            .init(algorithm: algorithm.converging(to: tolerance), weights: weights)
        }

        /// Writes a score for each vertex and reports how the iteration ended.
        @inlinable
        public func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) throws -> PageRankConvergence {
            let index = graph.centralityIndex()
            let vertices = index.descriptors
            let cancellation = GraphCancellation(Graph.self)
            var distribution: [Double] = []
            distribution.reserveCapacity(vertices.count)
            for vertex in vertices {
                guard !cancellation.hasRunOut else { throw CancellationError() }
                distribution.append(weights[vertex])
            }
            guard !cancellation.hasRunOut else { throw CancellationError() }
            if !distribution.isEmpty {
                guard distribution.allSatisfy({ $0.isFinite && $0 >= 0 }), let largest = distribution.max(), largest > 0 else {
                    throw PageRankError.invalidPersonalization
                }
                // Scale before summing so even weights near Double.greatestFiniteMagnitude are valid.
                for i in distribution.indices { distribution[i] /= largest }
                let sum = distribution.reduce(0, +)
                for i in distribution.indices { distribution[i] /= sum }
            }
            return algorithm.computation(on: graph).compute(index: index, distribution: distribution, storingIn: &scores, observation: observation)
        }

    }

    extension PageRankCentrality {
        /// Sets the convergence tolerance while keeping the damping factor and iteration limit.
        @inlinable
        public func converging(to tolerance: Double) -> Self {
            var copy = Self(dampingFactor: dampingFactor, maxIterations: maxIterations, tolerance: tolerance)
            copy.strength = strength
            return copy
        }

        /// Uses these weights for restarts and dead ends. The graph validates the distribution before writing any scores.
        @inlinable
        public func personalized<Weights: PropertyMap<Graph.VertexDescriptor, Double>>(by weights: Weights) -> PersonalizedPageRank<Graph, Weights> {
            .init(algorithm: self, weights: weights)
        }
    }

    extension PersonalizedPageRankAlgorithm {
        // Swift needs a concrete Self for implicit member lookup in the throwing overload.
        // The map here is only a type anchor. The caller supplies the actual map in personalized(by:).
        /// Starts a PageRank configuration for a throwing query such as `.pageRank().personalized(by: weights)`.
        @inlinable
        public static func pageRank<G>(dampingFactor: Double = 0.85, maxIterations: Int = 100, tolerance: Double = 1e-6) -> PageRankCentrality<G>
        where Self == PersonalizedPageRank<G, DictionaryPropertyMap<G.VertexDescriptor, Double>> {
            .init(dampingFactor: dampingFactor, maxIterations: maxIterations, tolerance: tolerance)
        }

        /// Uses these weights for random jumps and dead ends. Weights must be finite and
        /// nonnegative, with at least one positive weight on a nonempty graph.
        @inlinable
        public static func pageRank<G, Weights>(
            personalization weights: Weights,
            dampingFactor: Double = 0.85,
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == PersonalizedPageRank<G, Weights> {
            PageRankCentrality<G>(dampingFactor: dampingFactor, maxIterations: maxIterations, tolerance: tolerance).personalized(by: weights)
        }
    }
#endif
