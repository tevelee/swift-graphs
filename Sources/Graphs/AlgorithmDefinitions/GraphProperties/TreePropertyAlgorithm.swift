extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Checks if the graph is a tree using the specified algorithm.
    ///
    /// - Parameter algorithm: The tree property algorithm to use
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    public func isTree(
        using algorithm: some TreePropertyAlgorithm<Self>
    ) -> Bool {
        algorithm.isTree(in: self, observation: nil)
    }

    @available(*, unavailable, message: "Supply all vertices through VertexListGraph or pass a custom strategy to isTree(using:).")
    public func isTree() -> Bool { fatalError("unavailable") }
}

// MARK: - Default Implementations

extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
    /// Checks for an undirected tree or a directed tree pointing away from its unique root.
    /// The empty graph is also accepted. Repeated vertex descriptors count once.
    /// Parallel edges count separately.
    ///
    /// With a vertex list and outgoing rows, the built-in checks save each row
    /// for traversal. When an edge list is available, they use its logical count
    /// and reuse rows consumed by an induced subgraph.
    ///
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    public func isTree() -> Bool {
        isTree(using: .dfs())
    }
}

/// A protocol for tree property algorithms.
public protocol TreePropertyAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Checks if the graph is a tree.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional algorithm observation.
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    func isTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
}

extension ObservedAlgorithm: TreePropertyAlgorithm where Base: TreePropertyAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func isTree(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.isTree(in: graph, observation: combined) }
    }
}

extension TreePropertyAlgorithm {
    /// Checks whether a graph is a tree without observing algorithm events.
    @inlinable
    public func isTree(in graph: Graph) -> Bool {
        isTree(in: graph, observation: nil)
    }
}
