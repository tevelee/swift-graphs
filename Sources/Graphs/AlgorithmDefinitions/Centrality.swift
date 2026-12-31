/// A protocol for algorithms that compute vertex centrality measures.
///
/// Centrality algorithms measure the importance or influence of vertices in a graph.
/// Different centrality measures capture different aspects of importance:
/// - **Degree centrality**: Number of connections
/// - **Betweenness centrality**: Position on shortest paths
/// - **Closeness centrality**: Reciprocal of the mean outgoing distance to the other vertices
/// - **Eigenvector centrality**: Importance based on neighbors' importance
/// - **PageRank**: Importance based on link structure
public protocol CentralityAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes centrality values for all vertices in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to compute centrality for.
    ///   - observation: An optional algorithm observation.
    /// - Returns: Scores for all vertices, or `.incomplete` if the strategy cannot supply them.
    func centrality(in graph: Graph, observation: AlgorithmObservation<Event>?) -> CentralityResult<Graph.VertexDescriptor>
}

extension ObservedAlgorithm: CentralityAlgorithm where Base: CentralityAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func centrality(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> CentralityResult<Base.Graph.VertexDescriptor> {
        withObservation(observation) { base, combined in base.centrality(in: graph, observation: combined) }
    }
}

/// Represents the result of a centrality algorithm.
///
/// Contains both raw and normalized centrality values for all vertices in the graph.
/// Normalized values are scaled to the range [0, 1] for easier comparison.
public struct CentralityResult<Vertex: Hashable> {
    /// Whether the strategy produced scores for the whole graph, including an empty graph.
    ///
    /// An iterative strategy can supply all scores at its iteration limit. For PageRank
    /// convergence, use `centrality(storingIn:using:)` and inspect the returned `converged` flag.
    public let isComplete: Bool

    /// A result for a strategy that could not compute all scores. It contains no partial rankings.
    public static var incomplete: Self { Self() }

    private init() {
        isComplete = false
        values = [:]
        normalizedValues = [:]
        vertices = []
        maximumValue = nil
    }

    /// The raw centrality values for each vertex.
    public let values: [Vertex: Double]

    /// The normalized centrality values (0.0 to 1.0).
    ///
    /// Values are normalized using min-max scaling: (value - min) / (max - min).
    /// If all values are equal, normalized values are set to 0.0.
    /// Otherwise, positive infinity maps to 1 and negative infinity maps to 0.
    /// With only a positive infinite extreme, finite scores map to 0. With only a
    /// negative infinite extreme, they map to 1. With both, they map to 0.5.
    public let normalizedValues: [Vertex: Double]

    // A dictionary iterates in a different order in every process. Ties follow this order instead.
    @usableFromInline let vertices: [Vertex]
    @usableFromInline let maximumValue: Double?

    /// Creates a new centrality result whose tied vertices rank in an unspecified order.
    ///
    /// A NaN score makes the entire result `.incomplete`. Infinite scores are valid.
    ///
    /// - Parameter values: The centrality values for each vertex.
    @inlinable
    public init(values: [Vertex: Double]) {
        self.init(values: values, vertices: values.keys)
    }

    /// Creates a new centrality result that ranks tied vertices in the given order.
    ///
    /// A NaN score makes the entire result `.incomplete`. Infinite scores are valid.
    ///
    /// - Parameters:
    ///   - values: The centrality values for each vertex.
    ///   - vertices: Every vertex with a value, once each, usually in the order of the graph.
    @inlinable
    public init(values: [Vertex: Double], vertices: some Sequence<Vertex>) {
        // A NaN cannot participate in the ordering used by either ranking query.
        var minValue = Double.infinity
        var maxValue = -Double.infinity
        for score in values.values {
            guard !score.isNaN else {
                self = .incomplete
                return
            }
            minValue = min(minValue, score)
            maxValue = max(maxValue, score)
        }

        self.isComplete = true
        self.values = values
        self.vertices = Array(vertices)
        self.maximumValue = values.isEmpty ? nil : maxValue
        // An empty ranking or a single score level needs no scaling.
        // In particular, avoid subtracting two equal infinities.
        guard minValue < maxValue else {
            self.normalizedValues = values.mapValues { _ in 0.0 }
            return
        }

        let range = maxValue - minValue

        if range.isInfinite, maxValue.isFinite, minValue.isFinite {
            // Opposite finite extremes can overflow on subtraction. Scale both differences equally.
            let halfRange = maxValue / 2 - minValue / 2
            self.normalizedValues = values.mapValues { ($0 / 2 - minValue / 2) / halfRange }
        } else if range.isInfinite {
            // Take the limit as infinite endpoints move outwards at the same rate.
            let finiteLevel = minValue.isFinite ? 0.0 : (maxValue.isFinite ? 1.0 : 0.5)
            self.normalizedValues = values.mapValues { score in
                if score.isInfinite { return score > 0 ? 1 : 0 }
                return finiteLevel
            }
        } else {
            self.normalizedValues = values.mapValues { ($0 - minValue) / range }
        }
    }

    /// Gets the centrality value for a specific vertex.
    ///
    /// - Parameter vertex: The vertex to get the centrality for.
    /// - Returns: The centrality value, or 0.0 if not found.
    @inlinable
    public func centrality(for vertex: Vertex) -> Double {
        values[vertex] ?? 0.0
    }

    /// Gets the normalized centrality value for a specific vertex.
    ///
    /// - Parameter vertex: The vertex to get the normalized centrality for.
    /// - Returns: The normalized centrality value (0.0 to 1.0), or 0.0 if not found.
    @inlinable
    public func normalizedCentrality(for vertex: Vertex) -> Double {
        normalizedValues[vertex] ?? 0.0
    }

    /// Returns vertices sorted by centrality (highest first). Tied vertices keep the order of the graph.
    ///
    /// - Returns: An array of vertices sorted by centrality in descending order.
    @inlinable
    public func verticesByCentrality() -> [Vertex] {
        // Sorting is stable, so equal scores stay in graph order.
        scores.sorted { $0.value > $1.value }.map(\.vertex)
    }

    /// Returns the vertex with the highest centrality. The first of several tied vertices in the graph wins.
    ///
    /// - Returns: The vertex with the highest centrality, or `nil` if the result is empty.
    /// - Complexity: Expected O(k) time through the first maximum at position k (one-based)
    ///   and O(1) additional space.
    @inlinable
    public func mostCentralVertex() -> Vertex? {
        guard let maximumValue else { return nil }
        // Keep the best listed score even if a custom result omits the maximum from its order.
        var best: (vertex: Vertex, value: Double)?
        for vertex in vertices {
            guard let value = values[vertex] else { continue }
            if let best, !(best.value < value) { continue }
            if value == maximumValue { return vertex }
            best = (vertex, value)
        }
        return best?.vertex
    }

    @inlinable var scores: [(vertex: Vertex, value: Double)] {
        vertices.compactMap { vertex in values[vertex].map { (vertex, $0) } }
    }
}

extension CentralityResult: Sendable where Vertex: Sendable {}

extension CentralityResult: PropertyMap {
    /// The raw score for a vertex, or zero when absent, just like `centrality(for:)`.
    /// Use `values[vertex]` to distinguish a missing score from a recorded zero.
    @inlinable
    public subscript(vertex: Vertex) -> Double { centrality(for: vertex) }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Computes centrality using the specified algorithm.
    ///
    /// - Parameter algorithm: The centrality algorithm to use.
    /// - Returns: The centrality result containing values for all vertices.
    @inlinable
    public func centrality(
        using algorithm: some CentralityAlgorithm<Self>
    ) -> CentralityResult<VertexDescriptor> {
        algorithm.centrality(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Computes degree centrality as the default.
        ///
        /// Degree centrality is the simplest centrality measure, counting the number
        /// of connections each vertex has. This is a fast O(V + E) algorithm suitable
        /// for most initial analyses.
        ///
        /// - Returns: The centrality result using degree centrality.
        @inlinable
        public func centrality() -> CentralityResult<VertexDescriptor> {
            centrality(using: .degree())
        }
    }
#endif

extension CentralityAlgorithm {
    /// Computes centrality without observing algorithm events.
    @inlinable
    public func centrality(in graph: Graph) -> CentralityResult<Graph.VertexDescriptor> {
        centrality(in: graph, observation: nil)
    }
}
