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
    /// The source has distance zero when visited. A zero discovery or expansion budget yields no distance.
    @inlinable
    public func unweightedDistance<Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: Algorithm
    ) -> Int? where Algorithm.SearchSequence.Element: BreadthFirstVisit<VertexDescriptor> {
        if let bfs = algorithm as? BFSSearch<Self> {
            return shortestDistance(from: source, to: destination, using: bfs)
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
            shortestDistances(from: source, storingIn: &distances, using: bfs)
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
        return unweightedDistance(from: source, to: destination, storingIn: &distances)
    }

    /// Returns the distance to the destination and records the depths discovered before stopping.
    /// The map must initially contain nil at every vertex, including the source.
    @inlinable
    public func unweightedDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where VertexDescriptor: Equatable {
        recordDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances, until: { $0 == destination })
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
        unweightedDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances)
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
        recordDistances(fromAnyOf: sources, storingIn: &distances)
    }

    /// The map records the first discovery. Brandes also needs every edge between
    /// consecutive BFS levels, including parallel edges to an already discovered vertex.
    @inlinable
    @discardableResult
    func recordDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: inout Map,
        allowingStep: (VertexDescriptor, VertexDescriptor) -> Bool = { _, _ in true },
        onDiscovery: (VertexDescriptor, Int) -> Void = { _, _ in },
        onNextLevelEdge: (VertexDescriptor, VertexDescriptor) -> Void = { _, _ in },
        until reachedDestination: (VertexDescriptor) -> Bool = { _ in false }
    ) -> Int? {
        breadthFirstDistances(
            fromAnyOf: sources,
            storingIn: &distances,
            neighbors: { vertex in outgoingEdges(of: vertex).lazy.compactMap { destination(of: $0) } },
            isCancelled: { hasRunOut },
            allowingStep: allowingStep,
            onDiscovery: onDiscovery,
            onNextLevelEdge: onNextLevelEdge,
            until: reachedDestination
        )
    }
}

/// A queue shared by graph incidence and precomputed neighbor rows. The caller's
/// distance map also tracks discoveries and can span several connected components.
@inlinable
@discardableResult
func breadthFirstDistances<Vertex, Neighbors: Sequence<Vertex>, Map: MutablePropertyMap<Vertex, Int?>>(
    fromAnyOf sources: some Sequence<Vertex>,
    storingIn distances: inout Map,
    neighbors: (Vertex) -> Neighbors,
    isCancelled: () -> Bool = { false },
    allowingStep: (Vertex, Vertex) -> Bool = { _, _ in true },
    onDiscovery: (Vertex, Int) -> Void = { _, _ in },
    onExamination: (Vertex) -> Void = { _ in },
    onNextLevelEdge: (Vertex, Vertex) -> Void = { _, _ in },
    until reachedDestination: (Vertex) -> Bool = { _ in false }
) -> Int? {
    var frontier = Deque<(Vertex, Int)>()
    for source in sources {
        if isCancelled() { return nil }
        guard distances[source] == nil else { continue }
        distances[source] = 0
        if reachedDestination(source) { return 0 }
        frontier.append((source, 0))
    }
    while !isCancelled(), let (vertex, depth) = frontier.popFirst() {
        onExamination(vertex)
        if isCancelled() { return nil }
        let distance = depth + 1
        for next in neighbors(vertex) {
            if isCancelled() { return nil }
            if let known = distances[next] {
                if known == distance { onNextLevelEdge(vertex, next) }
                continue
            }
            guard allowingStep(vertex, next) else { continue }
            distances[next] = distance
            onDiscovery(next, distance)
            onNextLevelEdge(vertex, next)
            if reachedDestination(next) { return distance }
            frontier.append((next, distance))
        }
    }
    return nil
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
            var distances = SparsePropertyMap<Graph.VertexDescriptor, Int>()
            return graph.recordDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances, allowingStep: allowingStep, until: isGoal)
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
    @discardableResult
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        if observation == nil && !hasBudget {
            switch policy {
                case nil:
                    graph.unweightedDistances(from: source, storingIn: &distances)
                    return !graph.hasRunOut
                case .endpoints(let allows):
                    graph.recordDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances, allowingStep: allows)
                    return !graph.hasRunOut
                case .contextual: break
            }
        }
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        while let visit = iterator.next() {
            distances[visit.currentVertex] = Int(visit.depth())
        }
        return !graph.hasRunOut && iterator.exhausted
    }
}
