extension SearchAlgorithm {
    /// Explores vertices level by level, nearest first.
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }

    /// The same strategy as `bfs()`, spelled out.
    @inlinable
    public static func breadthFirst<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }
}

/// The breadth-first strategy, which visits every vertex at distance k before any at distance k + 1.
///
/// A search returns ``BreadthFirstSearchVisits``, which advances as you read it. The same strategy also answers
/// distance, shortest-path and traversal queries.
///
/// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
public struct BreadthFirstSearch<Graph: IncidenceGraph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    @usableFromInline
    enum TraversalPolicy {
        case endpoints((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)
        case contextual((BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool)

        @inlinable var allowsCandidate: (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool {
            switch self {
                case .endpoints(let allows): return { allows($0.from, $0.to) }
                case .contextual(let allows): return allows
            }
        }
    }

    @usableFromInline var rows: SearchRows<Graph>?
    @usableFromInline var policy: TraversalPolicy?
    @usableFromInline var discoveryLimit: Int?
    @usableFromInline var expansions = SearchBudget()

    @inlinable var hasBudget: Bool { discoveryLimit != nil || expansions.remaining != nil }

    /// Creates a new BFS search algorithm.
    @inlinable
    public init() {
        self.policy = nil
    }

    @inlinable func replacingPolicy(_ policy: TraversalPolicy) -> Self {
        var copy = self
        copy.policy = policy
        return copy
    }

    /// Allows steps according to their source and destination, in that order.
    /// Distance queries can evaluate endpoint policies directly in the distance map.
    @inlinable
    public func allowingTraversal(
        _ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool
    ) -> Self {
        switch policy {
            case nil: return replacingPolicy(.endpoints(predicate))
            case .endpoints(let earlier):
                return replacingPolicy(.endpoints(GraphCancellation(Graph.self).appendingRule(predicate, to: earlier)))
            case .contextual: return addingCandidateRule { predicate($0.from, $0.to) }
        }
    }

    /// Allows candidate tree edges using the edge descriptor and the current search snapshot.
    /// Chained policies are evaluated in declaration order until one rejects the step.
    /// Multi-source searches keep a separate discovery per origin for these rules.
    /// For counting or retaining tied paths use endpoint rules, a filtered graph or `withinHops`.
    /// A snapshot can distinguish routes that share the same vertex and depth.
    @inlinable
    public func allowingTraversal(
        _ predicate: @escaping (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool
    ) -> ContextualBreadthFirstSearch<Graph> {
        ContextualBreadthFirstSearch(addingCandidateRule(predicate))
    }

    @inlinable func addingCandidateRule(
        _ predicate: @escaping (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool
    ) -> Self {
        guard let earlier = policy?.allowsCandidate else {
            return replacingPolicy(.contextual(predicate))
        }
        return replacingPolicy(.contextual(GraphCancellation(Graph.self).appendingRule(predicate, to: earlier)))
    }

    /// Performs a breadth-first search from the source vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start search from.
    ///   - graph: The graph to search in.
    ///   - observation: An optional observation of the search progress.
    /// - Returns: A BFS algorithm instance.
    @inlinable
    public func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> BreadthFirstSearchVisits<Graph> {
        var search = BreadthFirstSearchVisits(
            on: graph,
            from: source,
            observation: observation,
            shouldTraverse: policy?.allowsCandidate
        )
        search.rows = rows
        search.discoveryLimit = discoveryLimit
        search.expansions = expansions
        return search
    }
}

extension BreadthFirstSearch: AlgorithmObserving {}

extension BreadthFirstSearch: ReplayingRowStrategy {}
