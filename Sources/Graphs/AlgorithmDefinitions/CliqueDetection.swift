#if GRAPHS_USES_TRAITS && !GRAPHS_CLIQUES
    @available(*, unavailable, message: "Enable the \"Cliques\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Collects the maximal cliques that meet the strategy’s requirements.
    ///
    /// A maximal clique cannot grow by adding a vertex. Several maximal
    /// cliques can have different sizes. For incremental results, use
    /// `graph.lazy.cliques(using:)` with a streaming strategy.
    @inlinable
    public func cliques(
        using algorithm: some CliqueDetectionAlgorithm<Self>
    ) -> CliqueDetectionResult<VertexDescriptor> {
        algorithm.cliques(in: self, observation: nil)
    }

    /// Streams maximal cliques that meet the configured size and membership requirements.
    @inlinable
    public func maximalCliques<A: MaximalCliqueSequenceAlgorithm<Self>>(using strategy: A) -> AlgorithmResults<[VertexDescriptor], A.Event> {
        strategy.maximalCliques(in: self)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Collects all maximal cliques using Bron–Kerbosch.
        ///
        /// An edge in either direction connects two members. To require edges in
        /// both directions, use `cliques(using: .bronKerbosch().requiringReciprocalEdges())`.
        /// To stop at the first qualifying clique, use `graph.lazy.cliques()`
        /// with `first(where:)`. See <doc:LazyQueries>.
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

/// The maximal cliques reported by a strategy.
///
/// Equality ignores the order of the cliques and their members, but counts
/// how many times the strategy reported each clique.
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

    /// Keeps each reported clique in order. Within a clique, only the first
    /// occurrence of each vertex remains. Different cliques may share vertices.
    /// - Complexity: Expected O(c + n) time for c cliques and n total entries.
    @inlinable
    public init(cliques: [[Vertex]]) {
        var groups = cliques
        for i in cliques.indices where cliques[i].count > 1 {
            let members = UniqueElements(cliques[i])
            if members.count != cliques[i].count { groups[i] = members.elements }
        }
        self.cliques = groups
    }

    // Bron–Kerbosch already visits each member at most once on a branch.
    @inlinable
    init(distinctMembers cliques: [[Vertex]]) {
        self.cliques = cliques
    }

    @inlinable
    var cliqueCounts: [Set<Vertex>: Int] {
        var counts: [Set<Vertex>: Int] = [:]
        for clique in cliques { counts[Set(clique), default: 0] += 1 }
        return counts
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
        cliques.contains { $0.count == vertices.count && $0.allSatisfy(vertices.contains) }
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
        return lhs.cliques == rhs.cliques || lhs.cliqueCounts == rhs.cliqueCounts
    }
}

extension CliqueDetectionResult: Hashable where Vertex: Hashable {
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(cliqueCounts)
    }
}

extension CliqueDetectionAlgorithm {
    /// Finds maximal cliques without observing algorithm events.
    @inlinable
    public func cliques(in graph: Graph) -> CliqueDetectionResult<Graph.VertexDescriptor> {
        cliques(in: graph, observation: nil)
    }
}
