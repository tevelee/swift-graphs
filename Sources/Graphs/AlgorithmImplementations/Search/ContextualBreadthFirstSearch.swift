/// A breadth-first strategy whose rules can inspect the current search snapshot.
///
/// Each vertex keeps one predecessor per origin. A rule can distinguish histories that
/// meet at the same vertex, so this strategy cannot count paths or retain tied predecessors.
/// Include the relevant history in the vertex descriptor to search those histories separately.
public struct ContextualBreadthFirstSearch<Graph: IncidenceGraph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    /// Events emitted by the underlying breadth-first search.
    public typealias Event = BreadthFirstSearch<Graph>.Event

    @usableFromInline let base: BreadthFirstSearch<Graph>

    @usableFromInline
    init(_ base: BreadthFirstSearch<Graph>) {
        self.base = base
    }

    /// Requires another candidate rule after the rules already attached.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (BreadthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        base.allowingTraversal(predicate)
    }

    /// Starts a lazy search using the configured rules and budgets.
    @inlinable
    public func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> BreadthFirstSearchVisits<Graph> {
        base.search(from: source, in: graph, observation: observation)
    }
}

extension ContextualBreadthFirstSearch: TraversalConfigurable, DiscoveryLimitConfigurable, ExpansionLimitConfigurable {
    /// Checks the endpoints after the earlier rules accept a candidate.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        Self(base.allowingTraversal(predicate))
    }

    /// Limits the number of edges from the source.
    @inlinable
    public func withinHops(_ maximum: Int) -> Self {
        Self(base.withinHops(maximum))
    }

    /// Stops discovering vertices at the limit and drains the queue.
    @inlinable
    public func stoppingAfterDiscovering(_ limit: Int) -> Self {
        Self(base.stoppingAfterDiscovering(limit))
    }

    /// Stops before examining the next queued vertex once the expansion budget is spent.
    @inlinable
    public func stoppingAfterExpanding(_ limit: Int) -> Self {
        Self(base.stoppingAfterExpanding(limit))
    }
}

extension ContextualBreadthFirstSearch: TraversalAlgorithm {
    /// Collects vertices and examined edges in breadth-first order.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        base.traverse(from: source, in: graph, observation: observation)
    }
}

extension ContextualBreadthFirstSearch: ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm {
    /// Finds the first goal reached by the configured search.
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        base.shortestPath(from: source, until: condition, in: graph, observation: observation)
    }

    /// Returns the hop count to the first goal reached.
    @inlinable
    public func shortestDistance(
        from source: Graph.VertexDescriptor,
        until isGoal: (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Int? {
        base.shortestDistance(from: source, until: isGoal, in: graph, observation: observation)
    }
}

extension ContextualBreadthFirstSearch: MultiSourceSearchAlgorithm, ShortestDistancesAlgorithm {
    /// Hop count from the winning origin.
    public typealias Distance = Int

    /// Tracks discoveries separately for each root, yielding the first arrival at each vertex.
    /// Each origin applies its own rules at shared vertices. For graphs with single-pass
    /// outgoing edges, each iterator retains the edges it reads for later origins.
    /// With R roots this can take O(R × (V + E)) time and O(R × V) space for discoveries,
    /// plus up to O(E) space when retaining edges.
    @inlinable
    public func search(
        fromAnyOf sources: [Graph.VertexDescriptor],
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> MultiSourceVisits<SearchSequence, Int> {
        base.search(fromAnyOf: sources, in: graph, observation: observation, separatingOrigins: true)
    }

    /// Records hop counts in the supplied empty map.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map {
        base.shortestDistances(from: source, in: graph, storingIn: emptyMap, observation: observation)
    }

    /// Writes each reached vertex's hop count into the caller's map.
    @discardableResult
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        base.shortestDistances(from: source, in: graph, storingIn: &distances, observation: observation)
    }
}

extension ContextualBreadthFirstSearch: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph {
    /// Saves the predecessor tree chosen by this search.
    @inlinable
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int> {
        base.shortestPaths(from: source, in: graph, observation: observation)
    }
}

extension ContextualBreadthFirstSearch: RowListingStrategy, StreamingRowStrategy {
    func sharingListing(_ vertices: [Graph.VertexDescriptor]) -> Self { .init(base.sharingListing(vertices)) }
    func sharingIncidences() -> Self { .init(base.sharingIncidences()) }
}
