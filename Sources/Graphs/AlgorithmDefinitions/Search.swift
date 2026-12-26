extension IncidenceGraph {
    /// Infers the graph type when saving a search strategy for later calls.
    ///
    /// ```swift
    /// let nearby = roads.searchStrategy(.bfs().withinHops(2))
    /// let visits = roads.search(from: home, using: nearby)
    /// ```
    ///
    /// Returns the strategy unchanged, without starting a search. You can apply it
    /// to any graph of this type. To share progress across destinations, use
    /// `settledPaths()` on a search instead.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func searchStrategy<Strategy: SearchAlgorithm<Self>>(_ strategy: Strategy) -> Strategy {
        strategy
    }

    /// Returns lazy visits. Each iterator starts a new search.
    ///
    /// To share progress across destinations, call `settledPaths()` on a BFS, Dijkstra or uniform-cost search.
    /// For a single route, start with `shortestPath(from:to:)`.
    ///
    /// - Parameters:
    ///   - source: The starting vertex for the search
    ///   - algorithm: The search algorithm to use
    /// - Returns: A sequence of search results
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func search<Algorithm: SearchAlgorithm>(
        from source: VertexDescriptor,
        using algorithm: Algorithm
    ) -> Algorithm.SearchSequence where Algorithm.Graph == Self {
        algorithm.search(from: source, in: self, observation: nil)
    }
}

// MARK: - Default Implementations

extension Graph where Self: IncidenceGraph, VertexDescriptor: Hashable {
    /// Performs a depth-first search starting from the specified vertex.
    ///
    /// - Parameter source: The starting vertex for the search
    /// - Returns: A depth-first search sequence
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func search(from source: VertexDescriptor) -> DepthFirstSearchVisits<Self> {
        search(from: source, using: .dfs())
    }
}

/// A protocol for graph search algorithms.
///
/// Search algorithms explore a graph in a systematic way, typically looking for
/// specific vertices or paths. This protocol provides a unified interface for
/// different search strategies. Strategies that store visited vertices in a set
/// require hashable descriptors. Other strategies may supply their own storage.
public protocol SearchAlgorithm<Graph>: AlgorithmObserving {
    /// The type of graph this algorithm operates on.
    associatedtype Graph: IncidenceGraph

    /// The type of sequence returned by the search.
    associatedtype SearchSequence: Sequence

    /// The event type published by the algorithm.
    associatedtype Event

    /// Performs a search of the graph starting from the specified vertex.
    ///
    /// - Parameters:
    ///   - source: The starting vertex for the search
    ///   - graph: The graph to search
    ///   - observation: An optional algorithm observation
    /// - Returns: A sequence of search results
    func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> SearchSequence
}

extension ObservedAlgorithm: SearchAlgorithm where Base: SearchAlgorithm {
    public typealias Graph = Base.Graph
    public typealias SearchSequence = Base.SearchSequence

    @inlinable
    public func search(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Base.SearchSequence {
        withObservation(observation) { base, combined in base.search(from: source, in: graph, observation: combined) }
    }
}

extension SearchAlgorithm {
    /// Creates a search sequence without observing algorithm events.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph
    ) -> SearchSequence {
        search(from: source, in: graph, observation: nil)
    }
}

/// A visit that reports the minimum number of allowed edges from the search source.
public protocol BreadthFirstVisit<Vertex> {
    /// The vertex descriptor type.
    associatedtype Vertex
    /// The vertex reached by this visit.
    var currentVertex: Vertex { get }
    /// The minimum edge count to the current vertex.
    func depth() -> Int
}
