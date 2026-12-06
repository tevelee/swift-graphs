import DequeModule

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum number of edges from the source to the destination, or nil if it is unreachable.
    /// Both endpoints must be vertices of the graph. A vertex is zero edges from itself.
    @inlinable
    public func unweightedDistance(from source: VertexDescriptor, to destination: VertexDescriptor) -> Int? {
        unweightedDistance(from: source, to: destination, storingIn: SparseDistances<VertexDescriptor, Int>())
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
        if let bfs = algorithm as? BFSSearch<Self>, case .endpoints(let allows) = bfs.policy {
            let distances = distances(
                from: source,
                storingIn: SparseDistances<VertexDescriptor, Int>(),
                allowingStep: allows,
                until: { $0 == destination }
            )
            return distances[destination]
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
        unweightedDistances(from: source, storingIn: SparseDistances<VertexDescriptor, Int>()).values
    }

    /// Returns the edge count to each vertex reached by the supplied breadth-first search.
    /// A traversal policy restricts which edges the search can follow.
    @inlinable
    public func unweightedDistances<Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        using algorithm: Algorithm
    ) -> [VertexDescriptor: Int] where Algorithm.SearchSequence.Element: BreadthFirstVisit<VertexDescriptor> {
        unweightedDistances(from: source, storingIn: SparseDistances<VertexDescriptor, Int>(), using: algorithm).values
    }

    /// Records the depth of each vertex reached by the supplied breadth-first search.
    /// Supply a map containing nil for every vertex. Unreached vertices keep that value.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>, Algorithm: SearchAlgorithm<Self>>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map,
        using algorithm: Algorithm
    ) -> Map where Algorithm.SearchSequence.Element: BreadthFirstVisit<VertexDescriptor> {
        if let bfs = algorithm as? BFSSearch<Self> {
            return bfs.shortestDistances(from: source, in: self, storingIn: emptyMap)
        }
        return search(from: source, using: algorithm).unweightedDistances(storingIn: emptyMap)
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
        return distances(from: source, storingIn: emptyMap, until: { $0 == destination })[destination]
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
        distances(from: source, storingIn: emptyMap)
    }

    @inlinable
    internal func distances<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map,
        allowingStep: (VertexDescriptor, VertexDescriptor) -> Bool = { _, _ in true },
        until reachedDestination: (VertexDescriptor) -> Bool = { _ in false }
    ) -> Map where Map.Key == VertexDescriptor, Map.Value == Int? {
        var distances = emptyMap
        distances[source] = 0
        var frontier: Deque = [(source, 0)]
        while let (vertex, depth) = frontier.popFirst() {
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), distances[next] == nil, allowingStep(vertex, next) else { continue }
                distances[next] = depth + 1
                if reachedDestination(next) { return distances }
                frontier.append((next, depth + 1))
            }
        }
        return distances
    }
}

extension BreadthFirstSearch.Result: BreadthFirstVisit {}

extension Sequence {
    @inlinable
    func unweightedDistances<Map: MutablePropertyMap>(storingIn emptyMap: Map) -> Map
    where Element: BreadthFirstVisit<Map.Key>, Map.Value == Int? {
        reduce(into: emptyMap) { distances, visit in
            distances[visit.currentVertex] = Int(visit.depth())
        }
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
        if observation == nil {
            switch policy {
                case nil: return graph.unweightedDistances(from: source, storingIn: emptyMap)
                case .endpoints(let allows): return graph.distances(from: source, storingIn: emptyMap, allowingStep: allows)
                case .contextual: break
            }
        }
        return search(from: source, in: graph, observation: observation).unweightedDistances(storingIn: emptyMap)
    }
}
