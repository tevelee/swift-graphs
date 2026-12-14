extension SearchAlgorithm {
    /// Creates a breadth-first search algorithm.
    ///
    /// - Returns: A BFS search algorithm instance.
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BFSSearch<Graph> {
        .init()
    }
}

/// A breadth-first search algorithm implementation for the SearchAlgorithm protocol.
///
/// This struct wraps the core BFS algorithm to provide a SearchAlgorithm interface,
/// making it easy to use BFS as a general search algorithm.
///
/// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
public struct BFSSearch<Graph: IncidenceGraph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Event = BreadthFirstSearch<Graph>.Event

    @usableFromInline
    enum TraversalPolicy {
        case endpoints((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)
        case contextual((BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool, mayDependOnPath: Bool)

        @inlinable var allowsCandidate: (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool {
            switch self {
                case .endpoints(let allows): return { allows($0.from, $0.to) }
                case .contextual(let allows, _): return allows
            }
        }
    }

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
            case .endpoints(let earlier): return replacingPolicy(.endpoints { earlier($0, $1) && predicate($0, $1) })
            case .contextual: return addingCandidateRule(mayDependOnPath: false) { predicate($0.from, $0.to) }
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
    ) -> Self {
        addingCandidateRule(mayDependOnPath: true, predicate)
    }

    @inlinable var mayDependOnPath: Bool {
        if case .contextual(_, let dependent) = policy { return dependent }
        return false
    }

    @inlinable func addingCandidateRule(
        mayDependOnPath: Bool,
        _ predicate: @escaping (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool
    ) -> Self {
        guard let earlier = policy?.allowsCandidate else {
            return replacingPolicy(.contextual(predicate, mayDependOnPath: mayDependOnPath))
        }
        return replacingPolicy(.contextual({ earlier($0) && predicate($0) }, mayDependOnPath: self.mayDependOnPath || mayDependOnPath))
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
    ) -> BreadthFirstSearch<Graph> {
        var search = BreadthFirstSearch(
            on: graph,
            from: source,
            observation: observation,
            shouldTraverse: policy?.allowsCandidate
        )
        search.discoveryLimit = discoveryLimit
        search.expansions = expansions
        return search
    }
}

extension BFSSearch: AlgorithmObserving {}
