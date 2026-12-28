extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Finds cut vertices and bridges. The Connectivity trait provides
    /// `.tarjan()` for graphs that list their vertices.
    ///
    /// - Parameter algorithm: The articulation points algorithm to use
    /// - Returns: The articulation points result containing cut vertices and bridges
    @inlinable
    public func articulationPoints(
        using algorithm: some ArticulationPointsAlgorithm<Self>
    ) -> ArticulationPointsResult<VertexDescriptor, EdgeDescriptor> {
        algorithm.articulationPoints(in: self, observation: nil)
    }

}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Finds articulation points (cut vertices) and bridges (cut edges) using Tarjan's algorithm as the default.
        ///
        /// - Returns: The articulation points result containing cut vertices and bridges
        @inlinable
        public func articulationPoints() -> ArticulationPointsResult<VertexDescriptor, EdgeDescriptor> {
            articulationPoints(using: .tarjan())
        }
    }
#endif

/// A protocol for articulation points algorithms.
public protocol ArticulationPointsAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds articulation points and bridges in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to analyze
    ///   - observation: An optional algorithm observation.
    /// - Returns: The articulation points result
    func articulationPoints(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> ArticulationPointsResult<Graph.VertexDescriptor, Graph.EdgeDescriptor>
}

extension ObservedAlgorithm: ArticulationPointsAlgorithm
where Base: ArticulationPointsAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func articulationPoints(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> ArticulationPointsResult<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor> {
        withObservation(observation) { base, combined in base.articulationPoints(in: graph, observation: combined) }
    }
}

// MARK: - Result Type

/// Represents the result of an articulation points algorithm.
public struct ArticulationPointsResult<Vertex: Hashable, Edge: Hashable> {
    /// The set of cut vertices (articulation points) in the graph.
    public let cutVertices: Set<Vertex>

    /// The bridge edges (cut edges) in the graph.
    public let bridges: [Edge]

    /// A set of bridge edges for efficient lookup.
    @usableFromInline
    let bridgeSet: Set<Edge>

    /// Creates a result that recognizes exactly the supplied bridge descriptors.
    /// Pass the graph to `init(in:cutVertices:bridges:)` to recognize opposite incidences too.
    @inlinable
    public init(cutVertices: Set<Vertex>, bridges: [Edge]) {
        self.init(cutVertices: cutVertices, bridges: bridges, members: bridges)
    }

    /// Creates a result for a custom strategy, keeping one representative per bridge.
    ///
    /// On a symmetric undirected graph, `isBridge(_:)` recognizes both incidences.
    /// Directed graphs and one-way filters keep only the supplied descriptors.
    /// The graph is not retained. If the opposite incidence cannot be obtained directly,
    /// construction can read each bridge destination’s outgoing row once. Supply readable rows.
    @inlinable
    public init(in graph: some IncidenceGraph<Vertex, Edge>, cutVertices: Set<Vertex>, bridges: [Edge]) {
        self.init(cutVertices: cutVertices, bridges: bridges, members: graph.membershipDescriptors(for: bridges))
    }

    @usableFromInline
    init(cutVertices: Set<Vertex>, bridges: [Edge], members: [Edge]) {
        self.cutVertices = cutVertices
        self.bridges = bridges
        self.bridgeSet = Set(members)
    }

    /// Returns whether the given vertex is an articulation point.
    @inlinable
    public func isArticulationPoint(_ vertex: Vertex) -> Bool {
        cutVertices.contains(vertex)
    }

    /// Returns whether the edge is a bridge. A result built with an undirected graph recognizes either orientation.
    @inlinable
    public func isBridge(_ edge: Edge) -> Bool {
        bridgeSet.contains(edge)
    }
}

extension ArticulationPointsResult: Sendable where Vertex: Sendable, Edge: Sendable {}

extension ArticulationPointsResult: Equatable where Vertex: Equatable, Edge: Equatable {
    @inlinable
    public static func == (lhs: ArticulationPointsResult, rhs: ArticulationPointsResult) -> Bool {
        lhs.cutVertices == rhs.cutVertices && lhs.bridgeSet == rhs.bridgeSet
    }
}

extension ArticulationPointsResult: Hashable {
    /// Hashes the cut vertices and the set of recognized bridge descriptors.
    /// The order of bridges and the chosen incidence of an undirected bridge do not matter.
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(cutVertices)
        hasher.combine(bridgeSet)
    }
}

extension ArticulationPointsAlgorithm {
    /// Finds articulation points and bridges without observing algorithm events.
    @inlinable
    public func articulationPoints(
        in graph: Graph
    ) -> ArticulationPointsResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        articulationPoints(in: graph, observation: nil)
    }
}
