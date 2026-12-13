import DequeModule

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum number of edges from the source to the destination, or nil if it is unreachable.
    /// Both endpoints must be vertices of the graph. A vertex is zero edges from itself.
    @inlinable
    public func unweightedDistance(from source: VertexDescriptor, to destination: VertexDescriptor) -> Int? {
        unweightedDistance(from: source, to: destination, storingIn: SparsePropertyMap<VertexDescriptor, Int>())
    }

    /// Returns the edge count when the supplied breadth-first search yields the destination.
    /// An endpoint-only BFS stops at discovery. Observed searches run until they yield the destination.
    /// A traversal policy may make the destination unreachable. A vertex is zero edges from itself.
    @inlinable
    public func unweightedDistance<Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: Algorithm
    ) -> Int? where Algorithm.SearchSequence.Element: BreadthFirstVisit<VertexDescriptor> {
        if source == destination { return 0 }
        if let bfs = algorithm as? BFSSearch<Self> {
            return bfs.shortestDistance(from: source, until: { $0 == destination }, in: self, observation: nil)
        }
        for visit in search(from: source, using: algorithm) where visit.currentVertex == destination {
            return Int(visit.depth())
        }
        return nil
    }

    /// Returns the minimum number of edges from the source to each reachable vertex.
    ///
    /// The source has distance zero. Vertices outside its reachable component have no entry.
    /// - Complexity: O(V + E) time and O(V) space over the reachable vertices and edges.
    @inlinable
    public func unweightedDistances(from source: VertexDescriptor) -> [VertexDescriptor: Int] {
        unweightedDistances(from: source, storingIn: SparsePropertyMap<VertexDescriptor, Int>()).values
    }

    /// Returns the minimum number of outgoing edges from any source to each reachable vertex.
    ///
    /// Each distinct source has distance zero. An empty source sequence produces an empty dictionary.
    @inlinable
    public func unweightedDistances(fromAnyOf sources: some Sequence<VertexDescriptor>) -> [VertexDescriptor: Int] {
        unweightedDistances(fromAnyOf: sources, storingIn: SparsePropertyMap<VertexDescriptor, Int>()).values
    }

    /// Returns the edge count to each vertex reached by the supplied breadth-first search.
    /// A traversal policy restricts which edges the search can follow.
    @inlinable
    public func unweightedDistances<Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        using algorithm: Algorithm
    ) -> [VertexDescriptor: Int] where Algorithm.SearchSequence.Element: BreadthFirstVisit<VertexDescriptor> {
        unweightedDistances(from: source, storingIn: SparsePropertyMap<VertexDescriptor, Int>(), using: algorithm).values
    }

    /// Records the depth of each vertex reached by the supplied breadth-first search.
    /// Supply a map containing nil for every vertex. Unreached vertices keep that value.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>, Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map,
        using algorithm: Algorithm
    ) -> Map where Algorithm.SearchSequence.Element: BreadthFirstVisit<VertexDescriptor> {
        var distances = emptyMap
        unweightedDistances(from: source, storingIn: &distances, using: algorithm)
        return distances
    }

    /// Writes each reached vertex's depth into the caller's initially nil map.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>, Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        storingIn distances: inout Map,
        using algorithm: Algorithm
    ) where Algorithm.SearchSequence.Element: BreadthFirstVisit<VertexDescriptor> {
        if let bfs = algorithm as? BFSSearch<Self> {
            bfs.shortestDistances(from: source, in: self, storingIn: &distances)
        } else {
            search(from: source, using: algorithm).recordDepths(in: &distances)
        }
    }
}

extension IncidenceGraph {
    /// Finds the distance between two vertices, stopping when the destination is first discovered.
    /// Supply a map containing nil for every vertex. The distance from a vertex to itself is zero.
    @inlinable
    public func unweightedDistance<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        storingIn emptyMap: Map
    ) -> Int? where VertexDescriptor: Equatable, Map.Key == VertexDescriptor, Map.Value == Int? {
        if source == destination { return 0 }
        var distances = emptyMap
        recordDistances(from: source, storingIn: &distances, until: { $0 == destination })
        return distances[destination]
    }

    /// Returns the distance to the destination and records the depths discovered before stopping.
    /// The map must initially contain nil at every vertex, including the source.
    @inlinable
    public func unweightedDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where VertexDescriptor: Equatable {
        if source == destination {
            distances[source] = 0
            return 0
        }
        recordDistances(from: source, storingIn: &distances, until: { $0 == destination })
        return distances[destination]
    }

    /// Records minimum edge counts in a vertex property map, such as a grid's vertex map.
    /// Breadth-first search uses this map to track visited vertices, so the vertex descriptor
    /// can be non-hashable. Supply a map containing nil for every vertex.
    /// Unreachable vertices keep that value.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map
    ) -> Map where Map.Key == VertexDescriptor, Map.Value == Int? {
        var distances = emptyMap
        unweightedDistances(from: source, storingIn: &distances)
        return distances
    }

    /// Writes the minimum edge count for each reachable vertex into an initially nil map.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        from source: VertexDescriptor,
        storingIn distances: inout Map
    ) {
        recordDistances(from: source, storingIn: &distances)
    }

    /// Returns the supplied map populated with minimum hop counts from the nearest source.
    ///
    /// Supply a map containing nil for every vertex. Unreachable vertices keep that value.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn emptyMap: Map
    ) -> Map {
        var distances = emptyMap
        unweightedDistances(fromAnyOf: sources, storingIn: &distances)
        return distances
    }

    /// Writes minimum hop counts from any of the sources into the caller's initially nil map.
    ///
    /// Seeds every distinct source at depth zero before following outgoing edges. Each reachable
    /// vertex is expanded once. An empty source sequence leaves the map untouched.
    /// - Complexity: O(S + V + E) time for S source entries and V vertices and E edges reached,
    ///   assuming constant-time map and graph access, with O(V) additional queue space.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: inout Map
    ) {
        var frontier = Deque<(VertexDescriptor, Int)>()
        for source in sources where distances[source] == nil {
            distances[source] = 0
            frontier.append((source, 0))
        }
        recordDistances(expanding: &frontier, storingIn: &distances)
    }

    @inlinable
    internal func recordDistances<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        storingIn distances: inout Map,
        allowingStep: (VertexDescriptor, VertexDescriptor) -> Bool = { _, _ in true },
        until reachedDestination: (VertexDescriptor) -> Bool = { _ in false }
    ) where Map.Key == VertexDescriptor, Map.Value == Int? {
        distances[source] = 0
        var frontier: Deque = [(source, 0)]
        recordDistances(expanding: &frontier, storingIn: &distances, allowingStep: allowingStep, until: reachedDestination)
    }

    @inlinable
    internal func recordDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        expanding frontier: inout Deque<(VertexDescriptor, Int)>,
        storingIn distances: inout Map,
        allowingStep: (VertexDescriptor, VertexDescriptor) -> Bool = { _, _ in true },
        until reachedDestination: (VertexDescriptor) -> Bool = { _ in false }
    ) {
        while let (vertex, depth) = frontier.popFirst() {
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), distances[next] == nil, allowingStep(vertex, next) else { continue }
                distances[next] = depth + 1
                if reachedDestination(next) { return }
                frontier.append((next, depth + 1))
            }
        }
    }
}

extension BreadthFirstSearch.Result: BreadthFirstVisit {}

extension Sequence {
    @inlinable
    func recordDepths<Map: MutablePropertyMap>(in distances: inout Map)
    where Element: BreadthFirstVisit<Map.Key>, Map.Value == Int? {
        for visit in self {
            distances[visit.currentVertex] = Int(visit.depth())
        }
    }
}

extension ShortestDistanceAlgorithm {
    /// Counts edges to the nearest goal using breadth-first search, optionally restricted by a traversal policy.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BFSSearch<Graph> {
        .init()
    }
}

extension BFSSearch: ShortestDistanceAlgorithm {
    /// Stops at discovery for an unobserved, endpoint-only policy and otherwise when the search yields a goal.
    @inlinable
    public func shortestDistance(
        from source: Graph.VertexDescriptor,
        until isGoal: (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Int? {
        func distance(allowingStep: (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Int? {
            if isGoal(source) { return 0 }
            var distances = SparsePropertyMap<Graph.VertexDescriptor, Int>()
            var goal: Graph.VertexDescriptor?
            graph.recordDistances(from: source, storingIn: &distances, allowingStep: allowingStep) { vertex in
                guard isGoal(vertex) else { return false }
                goal = vertex
                return true
            }
            return goal.flatMap { distances[$0] }
        }

        if observation == nil && !hasBudget {
            switch policy {
                case nil: return distance { _, _ in true }
                case .endpoints(let allows): return distance(allowingStep: allows)
                case .contextual: break
            }
        }
        for visit in search(from: source, in: graph, observation: observation) where isGoal(visit.currentVertex) {
            return Int(visit.depth())
        }
        return nil
    }
}

extension ShortestDistancesAlgorithm {
    /// Counts edges using breadth-first search, optionally restricted by a traversal policy.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BFSSearch<Graph> {
        .init()
    }
}

extension BFSSearch: ShortestDistancesAlgorithm {
    public typealias Distance = Int

    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn emptyMap: Map,
        observation: AlgorithmObservation<Event>?
    ) -> Map {
        var distances = emptyMap
        shortestDistances(from: source, in: graph, storingIn: &distances, observation: observation)
        return distances
    }

    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) {
        if observation == nil && !hasBudget {
            switch policy {
                case nil: return graph.unweightedDistances(from: source, storingIn: &distances)
                case .endpoints(let allows): return graph.recordDistances(from: source, storingIn: &distances, allowingStep: allows)
                case .contextual: break
            }
        }
        search(from: source, in: graph, observation: observation).recordDepths(in: &distances)
    }
}
