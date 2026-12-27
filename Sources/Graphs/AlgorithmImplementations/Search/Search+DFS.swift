extension SearchAlgorithm {
    /// Creates a depth-first search algorithm.
    ///
    /// - Returns: A DFS search algorithm instance.
    @inlinable
    public static func dfs<Graph>() -> Self where Self == DepthFirstSearch<Graph> {
        .init()
    }

    /// The same strategy as `dfs()`, spelled out.
    @inlinable
    public static func depthFirst<Graph>() -> Self where Self == DepthFirstSearch<Graph> {
        .init()
    }
}

/// The depth-first strategy, which follows each branch to its end before it backtracks.
///
/// A search returns ``DepthFirstSearchVisits``, which advances as you read it and yields a snapshot each time a vertex finishes.
///
/// With ``DepthFirstRevisitPolicy/whenShallower``, a vertex can yield another snapshot
/// with a shorter path. Earlier snapshots retain their original paths.
///
/// - Complexity: O(V + E) by default. With reopening, each vertex can be
///   examined once per distinct depth, in strictly decreasing order.
public struct DepthFirstSearch<Graph: IncidenceGraph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    @usableFromInline var shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?
    @usableFromInline var budget = SearchBudget()
    @usableFromInline var reopeningDepth: Int?
    @usableFromInline var rows: SearchRows<Graph>?

    /// Creates a new DFS search algorithm.
    @inlinable
    public init() {}

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(
        _ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool
    ) -> Self {
        let earlier = shouldTraverse
        let cancellation = GraphCancellation(Graph.self)
        var copy = self
        copy.shouldTraverse = { candidate in
            (earlier?(candidate) ?? true) && !cancellation.hasRunOut && predicate(candidate)
        }
        return copy
    }

    /// Performs a depth-first search from the source vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start search from.
    ///   - graph: The graph to search in.
    ///   - observation: An optional observation of the search progress.
    /// - Returns: A DFS algorithm instance.
    @inlinable
    public func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> DepthFirstSearchVisits<Graph> {
        DepthFirstSearchVisits(on: graph, from: source, observation: observation, strategy: self)
    }
}

extension DepthFirstSearch: AlgorithmObserving, ReplayingSearch {}
