#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Detects communities using the specified algorithm.
    ///
    /// - Parameter algorithm: The community detection algorithm to use
    /// - Returns: The community detection result
    @inlinable
    public func communities(
        using algorithm: some CommunityDetectionAlgorithm<Self>
    ) -> CommunityDetectionResult<VertexDescriptor> {
        algorithm.communities(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Groups vertices with Louvain using unit strength for each outgoing incidence.
        ///
        /// The graph supplies its vertex list and each distinct vertex's outgoing edges once.
        /// Isolated vertices remain in the partition.
        ///
        /// - Returns: The community detection result
        @inlinable
        public func communities() -> CommunityDetectionResult<VertexDescriptor> {
            communities(using: .louvain())
        }
    }
#endif

/// A protocol for community detection algorithms.
public protocol CommunityDetectionAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Detects communities in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to detect communities in
    ///   - observation: An optional algorithm observation.
    /// - Returns: The community detection result
    func communities(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> CommunityDetectionResult<Graph.VertexDescriptor>
}

extension ObservedAlgorithm: CommunityDetectionAlgorithm where Base: CommunityDetectionAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func communities(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> CommunityDetectionResult<Base.Graph.VertexDescriptor> {
        withObservation(observation) { base, combined in base.communities(in: graph, observation: combined) }
    }
}

// MARK: - Result Type

/// Represents the result of a community detection algorithm.
public struct CommunityDetectionResult<Vertex: Hashable> {
    /// The communities, where each inner array represents one community.
    public var communities: [[Vertex]] { partition.groups }

    /// The indexed groups shared by membership queries and quotient graphs.
    public let partition: VertexPartition<Vertex>

    /// A mapping from each vertex to its community index.
    public var vertexToCommunity: [Vertex: Int] { partition.vertexToGroup }

    /// The modularity score of the detected communities.
    public let modularity: Double

    /// The number of communities.
    public var communityCount: Int {
        communities.count
    }

    /// Creates a new result with the given communities.
    @inlinable
    public init(communities: [[Vertex]], modularity: Double = 0.0) {
        self.init(partition: VertexPartition(groups: communities), modularity: modularity)
    }

    /// Uses an existing partition and the supplied modularity score without recomputing either.
    /// - Complexity: O(1). The result shares the partition’s groups and membership index.
    @_disfavoredOverload
    @inlinable
    public init(partition: VertexPartition<Vertex>, modularity: Double = 0.0) {
        self.partition = partition
        self.modularity = modularity
    }

    @inlinable
    init(vertices: [Vertex], membership: [Int], modularity: Double, cancellation: GraphCancellation) {
        if let result = VertexPartition(vertices: vertices, membership: membership, cancellation: cancellation) {
            self.init(partition: result, modularity: modularity)
        } else {
            self.init(communities: [])
        }
    }

    /// Returns the community index for the given vertex.
    @inlinable
    public func communityIndex(for vertex: Vertex) -> Int? {
        partition.groupIndex(for: vertex)
    }

    /// Returns the community containing the given vertex.
    @inlinable
    public func community(containing vertex: Vertex) -> [Vertex]? {
        partition.group(containing: vertex)
    }

    /// Returns whether two vertices are in the same community.
    @inlinable
    public func areInSameCommunity(_ vertex1: Vertex, _ vertex2: Vertex) -> Bool {
        partition.areInSameGroup(vertex1, vertex2)
    }
}

extension CommunityDetectionResult: Sendable where Vertex: Sendable {}

extension CommunityDetectionResult: Equatable where Vertex: Equatable {
    /// Compares the community assignment and exact modularity, matching the fields used for hashing.
    @inlinable
    public static func == (lhs: CommunityDetectionResult<Vertex>, rhs: CommunityDetectionResult<Vertex>) -> Bool {
        lhs.partition == rhs.partition && lhs.modularity == rhs.modularity
    }
}

extension CommunityDetectionResult: Hashable where Vertex: Hashable {
    @inlinable
    public func hash(into hasher: inout Hasher) {
        partition.hash(into: &hasher)
        hasher.combine(modularity)
    }
}

extension CommunityDetectionAlgorithm {
    /// Detects communities without observing algorithm events.
    @inlinable
    public func communities(in graph: Graph) -> CommunityDetectionResult<Graph.VertexDescriptor> {
        communities(in: graph, observation: nil)
    }
}
