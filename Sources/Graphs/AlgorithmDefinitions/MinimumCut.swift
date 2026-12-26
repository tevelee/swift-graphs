/// A protocol for global minimum cut algorithms.
///
/// A global minimum cut partitions the vertices of a weighted graph into two non-empty sets
/// such that the total weight of edges crossing the partition is minimized — without specifying source or sink vertices.
///
/// - Note: Edges count in both directions, so a directed graph and its `.undirected()` view have the same minimum cuts.
public protocol MinimumCutAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
    /// The weight type for edge costs.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes the global minimum cut of the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to find the minimum cut for
    ///   - observation: An optional algorithm observation.
    /// - Returns: The minimum cut result, or `nil` if the graph has fewer than 2 vertices
    func minimumCut(in graph: Graph, observation: AlgorithmObservation<Event>?) -> MinimumCutResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>?
}

/// Represents the result of a global minimum cut computation.
public struct MinimumCutResult<Vertex: Hashable, Edge: Hashable, Weight: AdditiveArithmetic & Comparable> {
    /// The total weight of the cut (sum of edge weights crossing the partition).
    public let cutWeight: Weight

    /// The first partition of vertices.
    public let partitionA: Set<Vertex>

    /// The second partition of vertices.
    public let partitionB: Set<Vertex>

    /// The edges crossing the cut.
    public let cutEdges: [Edge]

    /// A set of cut edges for efficient O(1) lookup.
    @usableFromInline
    let cutEdgeSet: Set<Edge>

    /// Creates a new minimum cut result.
    ///
    /// - Parameters:
    ///   - cutWeight: The total weight of the cut
    ///   - partitionA: The first partition of vertices
    ///   - partitionB: The second partition of vertices
    ///   - cutEdges: The edges crossing the cut
    @inlinable
    public init(cutWeight: Weight, partitionA: Set<Vertex>, partitionB: Set<Vertex>, cutEdges: [Edge]) {
        self.init(cutWeight: cutWeight, partitionA: partitionA, partitionB: partitionB, cutEdges: cutEdges, members: cutEdges)
    }

    @usableFromInline
    init(cutWeight: Weight, partitionA: Set<Vertex>, partitionB: Set<Vertex>, cutEdges: [Edge], members: [Edge]) {
        self.cutWeight = cutWeight
        self.partitionA = partitionA
        self.partitionB = partitionB
        self.cutEdges = cutEdges
        self.cutEdgeSet = Set(members)
    }

    /// Returns whether the given edge is a cut edge. Either orientation in an undirected view identifies the same cut edge.
    ///
    /// - Parameter edge: The edge to check
    /// - Returns: True if the edge crosses the cut
    @inlinable
    public func isCutEdge(_ edge: Edge) -> Bool {
        cutEdgeSet.contains(edge)
    }
}

extension MinimumCutResult: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension MinimumCutResult: Equatable where Vertex: Equatable, Edge: Equatable, Weight: Equatable {
    @inlinable
    public static func == (lhs: MinimumCutResult, rhs: MinimumCutResult) -> Bool {
        lhs.cutWeight == rhs.cutWeight && lhs.partitionA == rhs.partitionA && lhs.partitionB == rhs.partitionB && lhs.cutEdgeSet == rhs.cutEdgeSet
    }
}

extension ObservedAlgorithm: MinimumCutAlgorithm where Base: MinimumCutAlgorithm {
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(MinimumCutAlgorithm, Weight)
        public typealias CutWeight = Base.Weight
    #endif
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    @inlinable
    public func minimumCut(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MinimumCutResult<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight>? {
        withObservation(observation) { base, combined in base.minimumCut(in: graph, observation: combined) }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph {
    /// Computes the global minimum cut using the specified algorithm.
    ///
    /// - Parameter algorithm: The minimum cut algorithm to use
    /// - Returns: The minimum cut result, or `nil` if the graph has fewer than 2 vertices
    @inlinable
    public func minimumCut<Weight: AdditiveArithmetic & Comparable>(
        using algorithm: some MinimumCutAlgorithm<Self, Weight>
    ) -> MinimumCutResult<VertexDescriptor, EdgeDescriptor, Weight>? {
        algorithm.minimumCut(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Finds the global minimum cut using Stoer-Wagner's algorithm as the default.
        ///
        /// - Parameter weight: The cost definition for edge weights
        /// - Returns: The minimum cut result, or `nil` if the graph has fewer than 2 vertices
        @inlinable
        public func minimumCut<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumCutResult<VertexDescriptor, EdgeDescriptor, Weight>? {
            minimumCut(using: .stoerWagner(weight: weight))
        }
    }
#endif

extension MinimumCutAlgorithm {
    /// Computes a minimum cut without observing algorithm events.
    @inlinable
    public func minimumCut(
        in graph: Graph
    ) -> MinimumCutResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>? {
        minimumCut(in: graph, observation: nil)
    }
}
