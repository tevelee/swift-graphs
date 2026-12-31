/// Shortest-path queries that keep the graph with their saved results.
///
/// Use `graph.bound.shortestPaths(from: start)` when several destinations
/// need routes in the same graph. This is equivalent to running
/// `graph.shortestPaths(from: start).bound(to: graph)`. The graph expression
/// is evaluated once, including when it creates a filtered view.
///
/// Keep the topology, costs and any captured inputs stable. Binding a reference
/// does not snapshot its contents. Use `unbound` on the result to keep just
/// the saved data. See <doc:ReusingResults>.
public struct BoundGraphQueries<Base: IncidenceGraph & VertexListGraph> where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base

    @inlinable init(_ graph: Base) { self.graph = graph }

    /// Saves minimum-hop paths, counting every edge as one step regardless of its value.
    @inlinable
    public func shortestPaths(from source: Base.VertexDescriptor) -> BoundPaths<Base, Int> {
        graph.shortestPaths(from: source).bound(to: graph)
    }

    /// Saves a single predecessor per reached vertex using the configured search.
    /// If a strategy supports both predecessor policies, specify `BoundPaths`
    /// as the result type to select this one.
    @_disfavoredOverload
    @inlinable
    public func shortestPaths<W: AdditiveArithmetic & Comparable>(
        from source: Base.VertexDescriptor,
        using strategy: some SingleSourceShortestPathAlgorithm<Base, W>
    ) -> BoundPaths<Base, W> {
        graph.shortestPaths(from: source, using: strategy).bound(to: graph)
    }

    /// Saves every optimal incoming edge without enumerating the tied paths.
    /// Use `pathCount(to:)` and `paths(to:)` on the result to reuse this search.
    @inlinable
    public func shortestPaths<W: AdditiveArithmetic & Comparable>(
        from source: Base.VertexDescriptor,
        using strategy: some SingleSourceAllShortestPathsAlgorithm<Base, W>
    ) -> BoundPathsWithAllPredecessors<Base, W> {
        graph.shortestPaths(from: source, using: strategy).bound(to: graph)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Saves minimum-cost paths with Dijkstra using nonnegative edge costs.
        /// For signed costs, choose a compatible strategy such as Bellman–Ford with `using:`.
        @inlinable
        public func shortestPaths<Weight: NonnegativeWeight>(
            from source: Base.VertexDescriptor,
            weight: CostDefinition<Base, Weight>
        ) -> BoundPaths<Base, Weight.Distance> {
            graph.shortestPaths(from: source, weight: weight).bound(to: graph)
        }
    #endif
}

extension BoundGraphQueries: Sendable where Base: Sendable {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Selects queries that pair each saved result with this graph.
    /// Selecting the query reads no graph data. Each call runs a new search.
    @inlinable public var bound: BoundGraphQueries<Self> { .init(self) }
}

extension BoundPaths {
    /// The saved row without the graph. Reading it shares the original storage
    /// and preserves the search status and any saved vertex order.
    @inlinable public var unbound: SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight> { paths }
}

extension BoundPathsWithAllPredecessors {
    /// The saved row without the graph. Reading it shares the original storage
    /// and preserves all predecessor edges in discovery order.
    @inlinable public var unbound: ShortestPathsWithAllPredecessors<Base.VertexDescriptor, Base.EdgeDescriptor, Weight> { saved }
}
