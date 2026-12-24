import OrderedCollections

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
/// The number of completed iterations and whether the scores met the convergence tolerance.
public struct PageRankConvergence: Equatable, Sendable {
    public let iterations: Int
    public let converged: Bool

    @inlinable
    public init(iterations: Int, converged: Bool) {
        self.iterations = iterations
        self.converged = converged
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
/// A centrality strategy that can write PageRank scores and report convergence.
public protocol PageRankAlgorithm<Graph>: CentralityAlgorithm {
    func centrality(
        in graph: Graph,
        storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
        observation: AlgorithmObservation<Event>?
    ) -> PageRankConvergence
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension ObservedAlgorithm: PageRankAlgorithm where Base: PageRankAlgorithm {
    @inlinable
    public func centrality(
        in graph: Base.Graph,
        storingIn scores: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Double>,
        observation: AlgorithmObservation<Base.Event>?
    ) -> PageRankConvergence {
        base.centrality(in: graph, storingIn: &scores, observation: combinedObservation(observation))
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
/// A PageRank strategy that validates its personalization before writing scores.
public protocol PersonalizedPageRankAlgorithm<Graph>: AlgorithmObserving {
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable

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
    public typealias Graph = Base.Graph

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
        var scores = KeyOrderRecorder(DictionaryPropertyMap<VertexDescriptor, Double>(defaultValue: 0))
        _ = try centrality(storingIn: &scores, using: algorithm)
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
