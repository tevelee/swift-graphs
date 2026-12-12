/// A protocol for graph isomorphism algorithms
public protocol IsomorphismAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph & EdgeListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Determines if two graphs are isomorphic.
    ///
    /// - Parameters:
    ///   - graph1: The first graph
    ///   - graph2: The second graph
    ///   - observation: An optional algorithm observation
    /// - Returns: `true` if the graphs are isomorphic, `false` otherwise
    @inlinable
    func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>?) -> Bool

    /// Finds an isomorphism mapping between two graphs.
    ///
    /// - Parameters:
    ///   - graph1: The first graph
    ///   - graph2: The second graph
    ///   - observation: An optional algorithm observation
    /// - Returns: A mapping from vertices of graph1 to vertices of graph2, or `nil` if not isomorphic
    @inlinable
    func findIsomorphism(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>?) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]?
}

extension ObservedAlgorithm: IsomorphismAlgorithm where Base: IsomorphismAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func areIsomorphic(_ graph1: Base.Graph, _ graph2: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.areIsomorphic(graph1, graph2, observation: combined) }
    }

    @inlinable
    public func findIsomorphism(
        _ graph1: Base.Graph,
        _ graph2: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> [Base.Graph.VertexDescriptor: Base.Graph.VertexDescriptor]? {
        withObservation(observation) { base, combined in base.findIsomorphism(graph1, graph2, observation: combined) }
    }
}

/// Result of an isomorphism check
public struct IsomorphismResult<Vertex: Hashable> {
    /// Whether the graphs are isomorphic.
    public let isIsomorphic: Bool
    /// The isomorphism mapping, if one exists.
    public let mapping: [Vertex: Vertex]?

    /// Creates a new isomorphism result.
    ///
    /// - Parameters:
    ///   - isIsomorphic: Whether the graphs are isomorphic
    ///   - mapping: The isomorphism mapping, if one exists
    @inlinable
    public init(isIsomorphic: Bool, mapping: [Vertex: Vertex]? = nil) {
        self.isIsomorphic = isIsomorphic
        self.mapping = mapping
    }
}

extension IsomorphismResult: Sendable where Vertex: Sendable {}

/// Extension to add isomorphism checking to graphs
extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Checks if this graph is isomorphic to another graph.
    ///
    /// - Parameters:
    ///   - other: The graph to compare against
    ///   - algorithm: The isomorphism algorithm to use
    /// - Returns: `true` if the graphs are isomorphic, `false` otherwise
    @inlinable
    public func isIsomorphic<Algorithm: IsomorphismAlgorithm<Self>>(
        to other: Self,
        using algorithm: Algorithm
    ) -> Bool {
        algorithm.areIsomorphic(self, other, observation: nil)
    }

    /// Finds an isomorphism mapping to another graph.
    ///
    /// - Parameters:
    ///   - other: The graph to compare against
    ///   - algorithm: The isomorphism algorithm to use
    /// - Returns: A mapping from vertices of this graph to vertices of the other graph, or `nil` if not isomorphic
    @inlinable
    public func findIsomorphism<Algorithm: IsomorphismAlgorithm<Self>>(
        to other: Self,
        using algorithm: Algorithm
    ) -> [VertexDescriptor: VertexDescriptor]? {
        algorithm.findIsomorphism(self, other, observation: nil)
    }

    /// Checks isomorphism and returns detailed result.
    ///
    /// - Parameters:
    ///   - other: The graph to compare against
    ///   - algorithm: The isomorphism algorithm to use
    /// - Returns: An `IsomorphismResult` containing the isomorphism status and mapping
    @inlinable
    public func isomorphismResult<Algorithm: IsomorphismAlgorithm<Self>>(
        with other: Self,
        using algorithm: Algorithm
    ) -> IsomorphismResult<VertexDescriptor> {
        let mapping = algorithm.findIsomorphism(self, other, observation: nil)
        return IsomorphismResult(isIsomorphic: mapping != nil, mapping: mapping)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        /// Checks if this graph is isomorphic to another graph using VF2 algorithm as the default.
        /// VF2 is a well-known and efficient algorithm for graph isomorphism.
        ///
        /// - Parameter other: The graph to compare against
        /// - Returns: `true` if the graphs are isomorphic, `false` otherwise
        @inlinable
        public func isIsomorphic(to other: Self) -> Bool {
            isIsomorphic(to: other, using: .vf2())
        }

        /// Finds an isomorphism mapping to another graph using VF2 algorithm as the default.
        ///
        /// - Parameter other: The graph to compare against
        /// - Returns: A mapping from vertices of this graph to vertices of the other graph, or `nil` if not isomorphic
        @inlinable
        public func findIsomorphism(to other: Self) -> [VertexDescriptor: VertexDescriptor]? {
            findIsomorphism(to: other, using: .vf2())
        }

        /// Checks isomorphism and returns detailed result using VF2 algorithm as the default.
        ///
        /// - Parameter other: The graph to compare against
        /// - Returns: An `IsomorphismResult` containing the isomorphism status and mapping
        @inlinable
        public func isomorphismResult(with other: Self) -> IsomorphismResult<VertexDescriptor> {
            isomorphismResult(with: other, using: .vf2())
        }
    }
#endif

extension IsomorphismAlgorithm {
    /// Checks graph isomorphism without observing algorithm events.
    @inlinable
    public func areIsomorphic(_ graph1: Graph, _ graph2: Graph) -> Bool {
        areIsomorphic(graph1, graph2, observation: nil)
    }

    /// Finds an isomorphism without observing algorithm events.
    @inlinable
    public func findIsomorphism(
        _ graph1: Graph,
        _ graph2: Graph
    ) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]? {
        findIsomorphism(graph1, graph2, observation: nil)
    }
}
