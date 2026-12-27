import OrderedCollections

/// The number of completed iterations and whether the scores met the convergence tolerance.
#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
public struct PageRankConvergence: Equatable, Sendable {
    /// The number of completed iterations.
    public let iterations: Int
    /// Whether the last iteration changed the scores by no more than the tolerance.
    public let converged: Bool

    /// Creates a report of a PageRank run.
    @inlinable
    public init(iterations: Int, converged: Bool) {
        self.iterations = iterations
        self.converged = converged
    }
}

/// A centrality strategy that can write PageRank scores and report convergence.
#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
public protocol PageRankAlgorithm<Graph>: CentralityAlgorithm {
    /// Writes a score for each vertex and reports how the iteration ended.
    func centrality(
        in graph: Graph,
        storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
        observation: AlgorithmObservation<Event>?
    ) -> PageRankConvergence
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension PageRankAlgorithm {
        /// Collects scores from the map-writing requirement without reading the graph again.
        ///
        /// The last score written for each vertex wins. Ties follow the order of the first
        /// writes, so write in graph order to preserve it. A full score vector is complete
        /// even at the iteration limit. Task cancellation on a cancellable graph returns
        /// `.incomplete` and discards the scores.
        @inlinable
        public func centrality(in graph: Graph, observation: AlgorithmObservation<Event>?) -> CentralityResult<Graph.VertexDescriptor> {
            graph.collectPageRank { scores in
                centrality(in: graph, storingIn: &scores, observation: observation)
            }
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension ObservedAlgorithm: PageRankAlgorithm where Base: PageRankAlgorithm {
    /// Writes a score for each vertex and reports how the iteration ended.
    @inlinable
    public func centrality(
        in graph: Base.Graph,
        storingIn scores: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Double>,
        observation: AlgorithmObservation<Base.Event>?
    ) -> PageRankConvergence {
        base.centrality(in: graph, storingIn: &scores, observation: combinedObservation(observation))
    }
}

/// A PageRank strategy that validates its personalization before writing scores.
#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
public protocol PersonalizedPageRankAlgorithm<Graph>: AlgorithmObserving {
    /// The graph whose vertices receive a score.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable

    /// Writes a score for each vertex and reports how the iteration ended.
    func centrality(
        in graph: Graph,
        storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
        observation: AlgorithmObservation<Event>?
    ) throws -> PageRankConvergence
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension ObservedAlgorithm: PersonalizedPageRankAlgorithm where Base: PersonalizedPageRankAlgorithm {
    /// The graph that the observed strategy ranks.
    public typealias Graph = Base.Graph

    /// Writes a score for each vertex and reports how the iteration ended.
    @inlinable
    public func centrality(
        in graph: Base.Graph,
        storingIn scores: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Double>,
        observation: AlgorithmObservation<Base.Event>?
    ) throws -> PageRankConvergence {
        try base.centrality(in: graph, storingIn: &scores, observation: combinedObservation(observation))
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Writes raw PageRank probabilities into the supplied map and returns convergence information.
    @inlinable
    public func centrality(
        storingIn scores: inout some MutablePropertyMap<VertexDescriptor, Double>,
        using algorithm: some PageRankAlgorithm<Self>
    ) -> PageRankConvergence {
        algorithm.centrality(in: self, storingIn: &scores, observation: nil)
    }

    /// Computes personalized PageRank and returns raw and normalized scores.
    @inlinable
    public func centrality(using algorithm: some PersonalizedPageRankAlgorithm<Self>) throws -> CentralityResult<VertexDescriptor> {
        try collectPageRank { scores in
            try centrality(storingIn: &scores, using: algorithm)
        }
    }

    @inlinable
    func collectPageRank(
        _ write: (inout KeyOrderRecorder<DictionaryPropertyMap<VertexDescriptor, Double>>) throws -> PageRankConvergence
    ) rethrows -> CentralityResult<VertexDescriptor> {
        guard !hasRunOut else { return .incomplete }
        var scores = KeyOrderRecorder(DictionaryPropertyMap<VertexDescriptor, Double>(defaultValue: 0))
        _ = try write(&scores)
        guard !hasRunOut else { return .incomplete }
        return CentralityResult(values: scores.base.values, vertices: scores.keys)
    }

    /// Writes raw personalized probabilities once per graph vertex. Invalid weights throw
    /// before any writes. Entries outside this graph retain their values.
    @inlinable
    public func centrality(
        storingIn scores: inout some MutablePropertyMap<VertexDescriptor, Double>,
        using algorithm: some PersonalizedPageRankAlgorithm<Self>
    ) throws -> PageRankConvergence {
        try algorithm.centrality(in: self, storingIn: &scores, observation: nil)
    }
}
