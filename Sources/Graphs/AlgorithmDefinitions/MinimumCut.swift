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
    /// - Returns: The minimum cut, or `nil` if the graph has fewer than two vertices
    ///   or the strategy cannot compute a cut for the supplied weights.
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

    /// One entry per crossing edge. Equal parallel edges appear once per occurrence.
    public let cutEdges: [Edge]

    // Use the same index for membership and equality. For an undirected cut
    // both incidences represent the same number of crossing edges.
    @usableFromInline
    let cutEdgeCounts: [Edge: Int]

    /// Creates a result that recognizes exactly the supplied cut edge descriptors.
    /// Pass the graph to `init(in:cutWeight:partitionA:partitionB:cutEdges:)` to recognize opposite incidences too.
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

    /// Creates a result for a custom strategy, keeping one representative per cut edge.
    ///
    /// On a symmetric undirected graph, `isCutEdge(_:)` recognizes both incidences.
    /// Directed graphs and one-way filters keep only the supplied descriptors.
    /// The graph is not retained. If the opposite incidence cannot be obtained directly,
    /// construction can read each cut edge destination’s outgoing row once. Supply readable rows.
    @inlinable
    public init(
        in graph: some IncidenceGraph<Vertex, Edge>,
        cutWeight: Weight,
        partitionA: Set<Vertex>,
        partitionB: Set<Vertex>,
        cutEdges: [Edge]
    ) {
        self.init(
            cutWeight: cutWeight,
            partitionA: partitionA,
            partitionB: partitionB,
            cutEdges: cutEdges,
            members: graph.membershipDescriptors(for: cutEdges)
        )
    }

    @usableFromInline
    init(cutWeight: Weight, partitionA: Set<Vertex>, partitionB: Set<Vertex>, cutEdges: [Edge], members: [Edge]) {
        let counts = GraphCancellation(enabled: false).cutEdgeCounts(for: members)
        self.init(cutWeight: cutWeight, partitionA: partitionA, partitionB: partitionB, cutEdges: cutEdges, counts: counts)
    }

    @usableFromInline
    init(cutWeight: Weight, partitionA: Set<Vertex>, partitionB: Set<Vertex>, cutEdges: [Edge], counts: [Edge: Int]) {
        self.cutWeight = cutWeight
        self.partitionA = partitionA
        self.partitionB = partitionB
        self.cutEdges = cutEdges
        self.cutEdgeCounts = counts
    }

    /// Returns whether the edge crosses the cut. A result built with an undirected graph recognizes either orientation.
    ///
    /// - Parameter edge: The edge to check
    /// - Returns: True if the edge crosses the cut
    @inlinable
    public func isCutEdge(_ edge: Edge) -> Bool {
        cutEdgeCounts[edge] != nil
    }
}

extension GraphCancellation {
    @usableFromInline
    func cutEdgeCounts<Edge: Hashable>(for members: [Edge]) -> [Edge: Int] {
        // Growing a dictionary can rehash earlier descriptors after a hash cancels the task.
        var counts = [Edge: Int](minimumCapacity: enabled ? members.count : 0)
        forEach(members) { counts[$0, default: 0] += 1 }
        return hasRunOut ? [:] : counts
    }
}

extension MinimumCutResult: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension MinimumCutResult: Equatable where Vertex: Equatable, Edge: Equatable, Weight: Equatable {
    /// Equal cuts have the same weight, partitions and crossing edges, including repetitions.
    /// The order of the edges and the choice of incidence on an undirected graph do not matter.
    @inlinable
    public static func == (lhs: MinimumCutResult, rhs: MinimumCutResult) -> Bool {
        lhs.cutWeight == rhs.cutWeight && lhs.partitionA == rhs.partitionA && lhs.partitionB == rhs.partitionB
            && lhs.cutEdges.count == rhs.cutEdges.count && lhs.cutEdgeCounts == rhs.cutEdgeCounts
    }
}

extension MinimumCutResult: Hashable where Weight: Hashable {
    /// Hashes the weight, the two partitions and the number of occurrences of each crossing edge.
    /// As in equality, either incidence of an undirected edge contributes the same counts.
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(cutWeight)
        hasher.combine(partitionA)
        hasher.combine(partitionB)
        hasher.combine(cutEdges.count)
        hasher.combine(cutEdgeCounts)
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
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Computes the global minimum cut using the specified algorithm.
    ///
    /// - Parameter algorithm: The minimum cut algorithm to use
    /// - Returns: The minimum cut, or `nil` if the graph has fewer than two vertices
    ///   or the strategy cannot compute a cut for the supplied weights.
    @inlinable
    public func minimumCut<Weight: AdditiveArithmetic & Comparable>(
        using algorithm: some MinimumCutAlgorithm<Self, Weight>
    ) -> MinimumCutResult<VertexDescriptor, EdgeDescriptor, Weight>? {
        algorithm.minimumCut(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Finds the global minimum cut using Stoer-Wagner's algorithm as the default.
        ///
        /// A separate edge list is optional. When available it determines the order
        /// of the crossing edges. Otherwise the result follows outgoing row order,
        /// taking each undirected edge from the endpoint listed first.
        ///
        /// - Parameter weight: A nonnegative weight for each link. Self-loops are ignored.
        /// - Returns: The minimum cut, or `nil` if there are fewer than two vertices,
        ///   a link between distinct vertices has a negative weight, or the task is cancelled
        ///   through a cancellation-aware graph.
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
