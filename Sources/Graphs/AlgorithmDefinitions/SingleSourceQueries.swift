/// Queries that share a starting vertex. Each operation runs its own search.
public struct SingleSourceQueries<Base: IncidenceGraph> {
    @usableFromInline let graph: Base
    @usableFromInline let source: Base.VertexDescriptor

    @inlinable
    init(graph: Base, source: Base.VertexDescriptor) {
        self.graph = graph
        self.source = source
    }
}

extension SingleSourceQueries: Sendable where Base: Sendable, Base.VertexDescriptor: Sendable {}

extension IncidenceGraph {
    /// Selects one starting vertex without traversing the graph.
    ///
    /// `graph.from(a).shortestPath(to: b)` and `graph.shortestPath(from: a, to: b)`
    /// run the same search. Save `shortestPaths()` to reuse a search across destinations.
    @inlinable
    public func from(_ source: VertexDescriptor) -> SingleSourceQueries<Self> {
        SingleSourceQueries(graph: self, source: source)
    }
}

extension SingleSourceQueries {
    /// Finds the shortest path between two vertices using the specified algorithm.
    @inlinable
    public func shortestPath(
        to destination: Base.VertexDescriptor,
        using algorithm: some ShortestPathAlgorithm<Base>
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        graph.shortestPath(from: source, to: destination, using: algorithm)
    }

    /// Finds the shortest path from source until a condition is met.
    @inlinable
    public func shortestPath(
        until condition: @escaping (Base.VertexDescriptor) -> Bool,
        using algorithm: some ShortestPathUntilAlgorithm<Base>
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        graph.shortestPath(from: source, until: condition, using: algorithm)
    }

    /// Finds a shortest path to a vertex matching the strategy's goal.
    @inlinable
    public func shortestPath<A: ShortestPathUntilAlgorithm & HasSearchGoal>(
        using algorithm: A
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? where A.Graph == Base, A.GoalVertex == Base.VertexDescriptor {
        graph.shortestPath(from: source, using: algorithm)
    }

    /// Returns the minimum cost of reaching a vertex matching the strategy's goal.
    @inlinable
    public func shortestDistance<A: ShortestDistanceAlgorithm & HasSearchGoal>(
        using algorithm: A
    ) -> A.Distance? where A.Graph == Base, A.GoalVertex == Base.VertexDescriptor {
        graph.shortestDistance(from: source, using: algorithm)
    }

    /// Returns the minimum cost to any reachable vertex satisfying the predicate.
    @inlinable
    public func shortestDistance<Distance>(
        until isGoal: (Base.VertexDescriptor) -> Bool,
        using algorithm: some ShortestDistanceAlgorithm<Base, Distance>
    ) -> Distance? {
        graph.shortestDistance(from: source, until: isGoal, using: algorithm)
    }

    /// Writes minimum costs into the supplied map. Initially every vertex must map to nil.
    @discardableResult
    @inlinable
    public func shortestDistances<Distance, Map: MutablePropertyMap<Base.VertexDescriptor, Distance?>>(
        storingIn distances: inout Map,
        using algorithm: some ShortestDistancesAlgorithm<Base, Distance>
    ) -> Bool {
        graph.shortestDistances(from: source, storingIn: &distances, using: algorithm)
    }

    /// Returns the minimum number of edges, stopping when the destination is first discovered.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<Base.VertexDescriptor, Int?>>(
        to destination: Base.VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where Base.VertexDescriptor: Equatable {
        graph.shortestDistance(from: source, to: destination, storingIn: &distances)
    }

    /// Counts hops to the first matching vertex discovered by breadth-first search.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<Base.VertexDescriptor, Int?>>(
        until isGoal: (Base.VertexDescriptor) -> Bool,
        storingIn distances: inout Map
    ) -> Int? {
        graph.shortestDistance(from: source, until: isGoal, storingIn: &distances)
    }

    /// Records minimum edge counts in a vertex property map, such as a grid's vertex map.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Base.VertexDescriptor, Int?>>(
        storingIn distances: inout Map
    ) {
        graph.shortestDistances(from: source, storingIn: &distances)
    }

    /// Returns lazy visits. Each iterator starts a new search.
    @inlinable
    public func search<Algorithm: SearchAlgorithm>(
        using algorithm: Algorithm
    ) -> Algorithm.SearchSequence where Algorithm.Graph == Base {
        graph.search(from: source, using: algorithm)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SingleSourceQueries where Base.VertexDescriptor: Hashable {
        /// Finds the shortest path between two vertices using Dijkstra's algorithm as the default.
        @inlinable
        public func shortestPath<Weight: NonnegativeWeight>(
            to destination: Base.VertexDescriptor,
            weight: CostDefinition<Base, Weight>
        ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            graph.shortestPath(from: source, to: destination, weight: weight)
        }

        /// Finds the shortest path from source until a condition is met using Dijkstra's algorithm as the default.
        @inlinable
        public func shortestPath<Weight: NonnegativeWeight>(
            until condition: @escaping (Base.VertexDescriptor) -> Bool,
            weight: CostDefinition<Base, Weight>
        ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            graph.shortestPath(from: source, until: condition, weight: weight)
        }

        /// Returns the minimum cost to the destination using Dijkstra, or nil if no distance was settled.
        @inlinable
        public func shortestDistance<W: NonnegativeWeight>(
            to destination: Base.VertexDescriptor,
            weight: CostDefinition<Base, W>
        ) -> W.Distance? {
            graph.shortestDistance(from: source, to: destination, weight: weight)
        }

        /// Returns the minimum cost to the nearest vertex satisfying the predicate using Dijkstra, or nil if none was settled.
        @inlinable
        public func shortestDistance<W: NonnegativeWeight>(
            until isGoal: (Base.VertexDescriptor) -> Bool,
            weight: CostDefinition<Base, W>
        ) -> W.Distance? {
            graph.shortestDistance(from: source, until: isGoal, weight: weight)
        }

        /// Returns the minimum cost from the source to each reachable vertex using Dijkstra.
        @inlinable
        public func shortestDistances<W: NonnegativeWeight>(
            weight: CostDefinition<Base, W>
        ) -> [Base.VertexDescriptor: W.Distance] {
            graph.shortestDistances(from: source, weight: weight)
        }
    }
#endif

extension SingleSourceQueries where Base.VertexDescriptor: Hashable {
    /// Starts a depth-first search at the selected vertex.
    @inlinable
    public func search() -> DepthFirstSearchVisits<Base> {
        graph.search(from: source)
    }

    /// Returns a path with the fewest edges, or nil if the destination is unreachable.
    @inlinable
    public func shortestPath(to destination: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        graph.shortestPath(from: source, to: destination)
    }

    /// Returns a path with the fewest edges to the first goal in breadth-first order, or nil if none is reachable.
    @inlinable
    public func shortestPath(until isGoal: @escaping (Base.VertexDescriptor) -> Bool) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        graph.shortestPath(from: source, until: isGoal)
    }

    /// Returns the minimum cost from the source to each vertex reached by the strategy.
    @inlinable
    public func shortestDistances<Distance>(
        using algorithm: some ShortestDistancesAlgorithm<Base, Distance>
    ) -> [Base.VertexDescriptor: Distance] {
        graph.shortestDistances(from: source, using: algorithm)
    }

    /// Returns the minimum number of edges from the source to the destination, or nil if it is unreachable.
    @inlinable
    public func shortestDistance(to destination: Base.VertexDescriptor) -> Int? {
        graph.shortestDistance(from: source, to: destination)
    }

    /// Counts edges to the nearest vertex that satisfies the predicate, ignoring stored costs.
    @inlinable
    public func shortestDistance(until isGoal: (Base.VertexDescriptor) -> Bool) -> Int? {
        graph.shortestDistance(from: source, until: isGoal)
    }

    /// Returns the minimum number of edges from the source to each reachable vertex.
    @inlinable
    public func shortestDistances() -> [Base.VertexDescriptor: Int] {
        graph.shortestDistances(from: source)
    }

    /// The source and every vertex reachable from it along outgoing edges.
    @inlinable
    public func reachableVertices() -> Set<Base.VertexDescriptor> {
        graph.reachableVertices(from: source)
    }

    /// Returns whether the destination can be reached from the source along outgoing edges.
    @inlinable
    public func hasPath(to destination: Base.VertexDescriptor) -> Bool {
        graph.hasPath(from: source, to: destination)
    }

    /// Returns the vertices visited by the supplied traversal, including any traversal policy it applies.
    @inlinable
    public func reachableVertices(
        using algorithm: some TraversalAlgorithm<Base>
    ) -> Set<Base.VertexDescriptor> {
        graph.reachableVertices(from: source, using: algorithm)
    }
}

extension SingleSourceQueries where Base.VertexDescriptor: Equatable {
    /// Returns the minimum cost to the destination, or nil if it is unreachable.
    @inlinable
    public func shortestDistance<Distance>(
        to destination: Base.VertexDescriptor,
        using algorithm: some ShortestDistanceAlgorithm<Base, Distance>
    ) -> Distance? {
        graph.shortestDistance(from: source, to: destination, using: algorithm)
    }
}

extension SingleSourceQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
    /// Saves distances and predecessor edges for repeated route queries from one source.
    @inlinable
    public func shortestPaths<Weight: AdditiveArithmetic & Comparable>(
        using algorithm: some SingleSourceShortestPathAlgorithm<Base, Weight>
    ) -> SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight> {
        graph.shortestPaths(from: source, using: algorithm)
    }

    /// Saves the routes with the fewest edges from one source, for repeated queries.
    @inlinable
    public func shortestPaths() -> SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Int> {
        graph.shortestPaths(from: source)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SingleSourceQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        /// Saves the cheapest routes from one source using Dijkstra, for repeated queries.
        @inlinable
        public func shortestPaths<Weight: NonnegativeWeight>(
            weight: CostDefinition<Base, Weight>
        ) -> SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight.Distance> {
            graph.shortestPaths(from: source, weight: weight)
        }
    }
#endif
