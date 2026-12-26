#if GRAPHS_USES_TRAITS && !GRAPHS_ADVANCED
    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Finds maximal cliques using the specified algorithm.
    ///
    /// - Parameter algorithm: The clique detection algorithm to use
    /// - Returns: The clique detection result
    @inlinable
    public func cliques(
        using algorithm: some CliqueDetectionAlgorithm<Self>
    ) -> CliqueDetectionResult<VertexDescriptor> {
        algorithm.cliques(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds maximal cliques using Bron-Kerbosch algorithm as the default.
        /// This is the most commonly used algorithm for clique detection.
        ///
        /// - Returns: The clique detection result
        @inlinable
        public func cliques() -> CliqueDetectionResult<VertexDescriptor> {
            cliques(using: .bronKerbosch())
        }
    }
#endif

/// A protocol for clique detection algorithms.
public protocol CliqueDetectionAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds maximal cliques in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to find cliques in
    ///   - observation: An optional algorithm observation.
    /// - Returns: The clique detection result
    func cliques(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> CliqueDetectionResult<Graph.VertexDescriptor>
}

extension ObservedAlgorithm: CliqueDetectionAlgorithm where Base: CliqueDetectionAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func cliques(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> CliqueDetectionResult<Base.Graph.VertexDescriptor> {
        withObservation(observation) { base, combined in base.cliques(in: graph, observation: combined) }
    }
}

// MARK: - Result Type

/// Represents the result of a clique detection algorithm.
public struct CliqueDetectionResult<Vertex: Hashable> {
    /// The maximal cliques, where each inner array represents one clique.
    public let cliques: [[Vertex]]

    /// The number of vertices in a largest clique, or zero without cliques.
    @inlinable
    public var maximumCliqueSize: Int {
        cliques.lazy.map(\.count).max() ?? 0
    }

    /// All cliques tied for largest cardinality, in result order.
    @inlinable
    public var maximumCliques: [[Vertex]] {
        cliques(ofSize: maximumCliqueSize)
    }

    /// The number of maximal cliques.
    @inlinable
    public var cliqueCount: Int {
        cliques.count
    }

    /// Creates a new result with the given cliques.
    @inlinable
    public init(cliques: [[Vertex]]) {
        self.cliques = cliques
    }

    /// Returns all cliques of a given size.
    @inlinable
    public func cliques(ofSize size: Int) -> [[Vertex]] {
        cliques.filter { $0.count == size }
    }

    /// Returns whether the result includes exactly this set of vertices as a maximal clique.
    ///
    /// A proper subset can be a clique in the graph and still be absent here.
    /// A strategy can also omit maximal cliques that fail its size or membership filters.
    @inlinable
    public func contains(clique vertices: Set<Vertex>) -> Bool {
        // Building a set takes longer than any of these checks, so only a matching clique gets that far.
        cliques.contains { $0.count >= vertices.count && $0.allSatisfy(vertices.contains) && Set($0) == vertices }
    }

    /// Returns all cliques containing the given vertex.
    @inlinable
    public func cliques(containing vertex: Vertex) -> [[Vertex]] {
        cliques.filter { $0.contains(vertex) }
    }
}

extension CliqueDetectionResult: Sendable where Vertex: Sendable {}

extension CliqueDetectionResult: Equatable where Vertex: Equatable {
    @inlinable
    public static func == (lhs: CliqueDetectionResult<Vertex>, rhs: CliqueDetectionResult<Vertex>) -> Bool {
        guard lhs.cliques.count == rhs.cliques.count else { return false }
        // Two runs of the same algorithm usually agree on the order as well.
        return lhs.cliques == rhs.cliques || Set(lhs.cliques.map { Set($0) }) == Set(rhs.cliques.map { Set($0) })
    }
}

extension CliqueDetectionResult: Hashable where Vertex: Hashable {
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(Set(cliques.map { Set($0) }))
    }
}

extension CliqueDetectionAlgorithm {
    /// Finds maximal cliques without observing algorithm events.
    @inlinable
    public func cliques(in graph: Graph) -> CliqueDetectionResult<Graph.VertexDescriptor> {
        cliques(in: graph, observation: nil)
    }
}
