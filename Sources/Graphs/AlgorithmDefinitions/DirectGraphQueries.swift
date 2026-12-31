extension IncidenceGraph {
    /// Visits each reachable vertex once, with its winning origin and distance.
    @inlinable
    public func search<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: A
    )
        -> MultiSourceVisits<A.SearchSequence, A.Distance> where A.Graph == Self
    {
        fromAnyOf(sources).search(using: algorithm)
    }

    /// Records distances from the nearest source, omitting vertices outside the search budget.
    @inlinable
    public func shortestDistances<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: A
    )
        -> [VertexDescriptor: A.Distance] where A.Graph == Self, VertexDescriptor: Hashable
    {
        fromAnyOf(sources).shortestDistances(using: algorithm)
    }

    /// Writes each settled distance into the caller's initially empty map.
    @discardableResult
    @inlinable
    public func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<VertexDescriptor, A.Distance?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn map: inout M,
        using algorithm: A
    ) -> Bool where A.Graph == Self {
        fromAnyOf(sources).shortestDistances(storingIn: &map, using: algorithm)
    }

    /// Preserves saved function references that write distances without returning a completion flag.
    @_disfavoredOverload
    @inlinable
    public func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<VertexDescriptor, A.Distance?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn map: inout M,
        using algorithm: A
    ) where A.Graph == Self {
        let _: Bool = fromAnyOf(sources).shortestDistances(storingIn: &map, using: algorithm)
    }

    /// Returns the supplied map populated with costs from the nearest root.
    @inlinable
    public func shortestDistances<A: MultiSourceSearchAlgorithm, M: MutablePropertyMap<VertexDescriptor, A.Distance?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn emptyMap: M,
        using algorithm: A
    ) -> M where A.Graph == Self {
        var result = emptyMap
        fromAnyOf(sources).shortestDistances(storingIn: &result, using: algorithm)
        return result
    }

    /// Returns the distance to the destination or first matching vertex.
    @inlinable
    public func shortestDistance<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Self {
        fromAnyOf(sources).shortestDistance(to: destination, using: algorithm)
    }

    /// Returns the minimum cost from any source to a vertex that satisfies the predicate.
    @inlinable
    public func shortestDistance<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        until isGoal: (VertexDescriptor) -> Bool,
        using algorithm: A
    ) -> A.Distance? where A.Graph == Self {
        fromAnyOf(sources).shortestDistance(until: isGoal, using: algorithm)
    }

    /// Finds a shortest path to the destination or first matching vertex.
    @inlinable
    public func shortestPath<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        using algorithm: A
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? where A.Graph == Self {
        fromAnyOf(sources).shortestPath(to: destination, using: algorithm)
    }

    /// Returns a shortest path from any source to the first matching vertex to settle.
    @inlinable
    public func shortestPath<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        until isGoal: (VertexDescriptor) -> Bool,
        using algorithm: A
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? where A.Graph == Self {
        fromAnyOf(sources).shortestPath(until: isGoal, using: algorithm)
    }

    /// Finds the fewest edges from any source using the supplied map for discovery.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        storingIn distances: consuming Map
    ) -> Int? where VertexDescriptor: Equatable {
        var result = distances
        return fromAnyOf(sources).shortestDistance(to: destination, storingIn: &result)
    }

    /// Records minimum hop counts in the caller's initially nil map until the destination is discovered.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where VertexDescriptor: Equatable {
        fromAnyOf(sources).shortestDistance(to: destination, storingIn: &distances)
    }

    /// Counts hops to the first matching vertex, recording discoveries in an initially nil map.
    /// The map identifies vertices, so the descriptors need no equality or hashing.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        until isGoal: (VertexDescriptor) -> Bool,
        storingIn distances: inout Map
    ) -> Int? {
        fromAnyOf(sources).shortestDistance(until: isGoal, storingIn: &distances)
    }

    /// Returns the supplied map populated with minimum hop counts from the nearest source.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: consuming Map
    ) -> Map {
        var result = distances
        fromAnyOf(sources).shortestDistances(storingIn: &result)
        return result
    }

    /// Writes minimum hop counts from any of the sources into the caller's initially nil map.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: inout Map
    ) {
        fromAnyOf(sources).shortestDistances(storingIn: &distances)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns a path with the fewest edges from any of the sources, or nil if none reaches the destination.
    @inlinable
    public func shortestPath(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        fromAnyOf(sources).shortestPath(to: destination)
    }

    /// Returns a path with the fewest edges from any source to a matching vertex.
    @inlinable
    public func shortestPath(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        until isGoal: (VertexDescriptor) -> Bool
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        fromAnyOf(sources).shortestPath(until: isGoal)
    }

    /// Returns the fewest edges from any source to the destination.
    @inlinable
    public func shortestDistance(fromAnyOf sources: some Sequence<VertexDescriptor>, to destination: VertexDescriptor) -> Int? {
        fromAnyOf(sources).shortestDistance(to: destination)
    }

    /// Counts hops from the nearest source to a matching vertex, ignoring stored costs.
    /// A matching source returns zero without reading later sources. Returns nil if no match is reachable.
    @inlinable
    public func shortestDistance(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        until isGoal: (VertexDescriptor) -> Bool
    ) -> Int? {
        fromAnyOf(sources).shortestDistance(until: isGoal)
    }

    /// Returns the minimum number of outgoing edges from any source to each reachable vertex.
    @inlinable
    public func shortestDistances(fromAnyOf sources: some Sequence<VertexDescriptor>) -> [VertexDescriptor: Int] {
        fromAnyOf(sources).shortestDistances()
    }

    /// The union of the sources' reachable sets, visiting each vertex once.
    @inlinable
    public func reachableVertices(fromAnyOf sources: some Sequence<VertexDescriptor>) -> Set<VertexDescriptor> {
        fromAnyOf(sources).reachableVertices()
    }

    /// Unions the results of one traversal per distinct source, in source order.
    @inlinable
    public func reachableVertices(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: some TraversalAlgorithm<Self>
    ) -> Set<VertexDescriptor> {
        fromAnyOf(sources).reachableVertices(using: algorithm)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Returns the cheapest path from any of the sources using Dijkstra, or nil if none reaches the destination.
        @inlinable
        public func shortestPath<Weight: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            fromAnyOf(sources).shortestPath(to: destination, weight: weight)
        }

        /// Returns a cheapest path from any source to a matching vertex using Dijkstra.
        @inlinable
        public func shortestPath<Weight: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            fromAnyOf(sources).shortestPath(until: isGoal, weight: weight)
        }

        /// Returns the minimum cost from any of the sources to the destination.
        @inlinable
        public func shortestDistance<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? {
            fromAnyOf(sources).shortestDistance(to: destination, weight: weight)
        }

        /// Returns the minimum cost from any source to a matching vertex using Dijkstra.
        @inlinable
        public func shortestDistance<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? {
            fromAnyOf(sources).shortestDistance(until: isGoal, weight: weight)
        }

        /// Returns the minimum cost from the nearest source to each reachable vertex using Dijkstra.
        @inlinable
        public func shortestDistances<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] {
            fromAnyOf(sources).shortestDistances(weight: weight)
        }
    }
#endif

extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Equatable {
    /// Indexes the winning routes from one nearest-source search.
    @inlinable
    public func searchForest<A: MultiSourceSearchAlgorithm>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: A
    ) -> IndexedRootedForest<Self>? where A.Graph == Self {
        fromAnyOf(sources).searchForest(using: algorithm)
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Runs one distance query per requested source, in vertex order.
    @inlinable
    public func distanceRows<D>(
        using strategy: some ShortestDistancesAlgorithm<Self, D>
    ) -> some Sequence<DistanceRow<VertexDescriptor, D>> {
        allPairs.distanceRows(using: strategy)
    }

    /// Runs a single-source strategy on demand for each listed vertex, in order.
    @inlinable
    public func shortestPathRows<W: AdditiveArithmetic & Comparable>(
        using strategy: some SingleSourceShortestPathAlgorithm<Self, W>
    ) -> some Sequence<SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, W>> {
        allPairs.shortestPathRows(using: strategy)
    }
}

extension IncidenceGraph where Self: VertexListGraph {
    /// Computes shortest paths between all pairs of vertices using the specified algorithm.
    @inlinable
    public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
        using algorithm: some ShortestPathsForAllPairsAlgorithm<Self, Weight>
    ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> {
        allPairs.shortestPaths(using: algorithm)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds shortest paths between all pairs of vertices using Floyd-Warshall algorithm as the default.
        @inlinable
        public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> {
            allPairs.shortestPaths(weight: weight)
        }
    }
#endif

// MARK: - Previous names for multi-source hop counts

extension IncidenceGraph {
    /// Finds the fewest edges from any source using the supplied map for discovery.
    @available(*, deprecated, renamed: "shortestDistance(fromAnyOf:to:storingIn:)")
    @inlinable
    public func unweightedDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        storingIn distances: consuming Map
    ) -> Int? where VertexDescriptor: Equatable {
        shortestDistance(fromAnyOf: sources, to: destination, storingIn: distances)
    }

    /// Records minimum hop counts in the caller's initially nil map until the destination is discovered.
    @available(*, deprecated, renamed: "shortestDistance(fromAnyOf:to:storingIn:)")
    @inlinable
    public func unweightedDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where VertexDescriptor: Equatable {
        shortestDistance(fromAnyOf: sources, to: destination, storingIn: &distances)
    }

    /// Returns the supplied map populated with minimum hop counts from the nearest source.
    @available(*, deprecated, renamed: "shortestDistances(fromAnyOf:storingIn:)")
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: consuming Map
    ) -> Map {
        shortestDistances(fromAnyOf: sources, storingIn: distances)
    }

    /// Writes minimum hop counts from any of the sources into the caller's initially nil map.
    @available(*, deprecated, renamed: "shortestDistances(fromAnyOf:storingIn:)")
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: inout Map
    ) {
        shortestDistances(fromAnyOf: sources, storingIn: &distances)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the fewest edges from any source to the destination.
    @available(*, deprecated, renamed: "shortestDistance(fromAnyOf:to:)")
    @inlinable
    public func unweightedDistance(fromAnyOf sources: some Sequence<VertexDescriptor>, to destination: VertexDescriptor) -> Int? {
        shortestDistance(fromAnyOf: sources, to: destination)
    }

    /// Returns the minimum number of outgoing edges from any source to each reachable vertex.
    @available(*, deprecated, renamed: "shortestDistances(fromAnyOf:)")
    @inlinable
    public func unweightedDistances(fromAnyOf sources: some Sequence<VertexDescriptor>) -> [VertexDescriptor: Int] {
        shortestDistances(fromAnyOf: sources)
    }
}
