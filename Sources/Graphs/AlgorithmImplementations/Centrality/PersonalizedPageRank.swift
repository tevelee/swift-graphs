#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// A personalization map contained a negative or nonfinite weight, or gave every vertex zero weight.
    public enum PageRankError: Error, Equatable {
        case invalidPersonalization
    }

    /// A PageRank strategy that validates its personalization before writing scores.
    public protocol PersonalizedPageRankAlgorithm<Graph>: AlgorithmObserving {
        associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable

        func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) throws -> PageRankConvergence
    }

    /// PageRank with caller-supplied weights for random jumps and redistribution at dead ends.
    public struct PersonalizedPageRank<Graph: IncidenceGraph & VertexListGraph, Weights: PropertyMap<Graph.VertexDescriptor, Double>>:
        PersonalizedPageRankAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Event = PageRankCentrality<Graph>.Event

        let algorithm: PageRankCentralityAlgorithm<Graph>
        let weights: Weights

        public func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) throws -> PageRankConvergence {
            let vertices = Array(graph.vertices())
            var distribution = vertices.map { weights[$0] }
            if !distribution.isEmpty {
                guard distribution.allSatisfy({ $0.isFinite && $0 >= 0 }), let largest = distribution.max(), largest > 0 else {
                    throw PageRankError.invalidPersonalization
                }
                // Scale before summing so even weights near Double.greatestFiniteMagnitude are valid.
                for i in distribution.indices { distribution[i] /= largest }
                let sum = distribution.reduce(0, +)
                for i in distribution.indices { distribution[i] /= sum }
            }
            return algorithm.computation(on: graph).compute(vertices: vertices, distribution: distribution, storingIn: &scores, observation: observation)
        }

    }

    extension PersonalizedPageRankAlgorithm {
        /// Uses these weights for random jumps and dead ends. Weights must be finite and
        /// nonnegative, with at least one positive weight on a nonempty graph.
        public static func pageRank<G, Weights>(
            personalization weights: Weights,
            dampingFactor: Double = 0.85,
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == PersonalizedPageRank<G, Weights> {
            Self(algorithm: .init(dampingFactor: dampingFactor, maxIterations: maxIterations, tolerance: tolerance), weights: weights)
        }
    }

    extension ObservedAlgorithm: PersonalizedPageRankAlgorithm where Base: PersonalizedPageRankAlgorithm {
        public typealias Graph = Base.Graph

        public func centrality(
            in graph: Base.Graph,
            storingIn scores: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Base.Event>?
        ) throws -> PageRankConvergence {
            try base.centrality(in: graph, storingIn: &scores, observation: self.observation.followed(by: observation))
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Computes personalized PageRank and returns raw and normalized scores.
        public func centrality(using algorithm: some PersonalizedPageRankAlgorithm<Self>) throws -> CentralityResult<VertexDescriptor> {
            var scores = DictionaryPropertyMap<VertexDescriptor, Double>(defaultValue: 0)
            _ = try centrality(storingIn: &scores, using: algorithm)
            return CentralityResult(values: scores.values)
        }

        /// Writes raw personalized probabilities once per graph vertex. Invalid weights throw
        /// before any writes. Entries outside this graph retain their values.
        public func centrality(
            storingIn scores: inout some MutablePropertyMap<VertexDescriptor, Double>,
            using algorithm: some PersonalizedPageRankAlgorithm<Self>
        ) throws -> PageRankConvergence {
            try algorithm.centrality(in: self, storingIn: &scores, observation: nil)
        }
    }
#endif
