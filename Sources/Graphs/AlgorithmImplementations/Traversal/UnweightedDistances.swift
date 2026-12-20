import DequeModule

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum number of edges from the source to the destination, or nil if it is unreachable.
    /// Both endpoints must be vertices of the graph. A vertex is zero edges from itself.
    @inlinable
    public func unweightedDistance(from source: VertexDescriptor, to destination: VertexDescriptor) -> Int? {
        unweightedDistance(from: source, to: destination, storingIn: SparsePropertyMap<VertexDescriptor, Int>())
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
        guard !hasRunOut else { return nil }
        if source == destination { return hasRunOut ? nil : 0 }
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
        let cancellation = GraphCancellation(Self.self)
        if cancellation.enabled {
            recordDistances(fromAnyOf: cancellation.elements(sources), storingIn: &distances)
        } else {
            recordDistances(fromAnyOf: sources, storingIn: &distances)
        }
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
            entries: { outgoingEdges(of: $0) },
            project: { destination(of: $0) },
            cancellation: GraphCancellation(Self.self),
            allowingStep: allowingStep,
            onDiscovery: onDiscovery,
            onNextLevelEdge: onNextLevelEdge,
            until: reachedDestination
        )
    }
}

/// Project outgoing edges or precomputed neighbors inside the loop to avoid
/// allocating a lazy adapter per vertex. The distance map tracks discoveries
/// and can span several connected components.
@inlinable
@discardableResult
func breadthFirstDistances<Vertex, Entries: Sequence, Map: MutablePropertyMap<Vertex, Int?>>(
    fromAnyOf sources: some Sequence<Vertex>,
    storingIn distances: inout Map,
    entries: (Vertex) -> Entries,
    project: (Entries.Element) -> Vertex?,
    cancellation: GraphCancellation,
    allowingStep: (Vertex, Vertex) -> Bool = { _, _ in true },
    onDiscovery: (Vertex, Int) -> Void = { _, _ in },
    onExamination: (Vertex) -> Void = { _ in },
    onNextLevelEdge: (Vertex, Vertex) -> Void = { _, _ in },
    until reachedDestination: (Vertex) -> Bool = { _ in false }
) -> Int? {
    // A caller-owned map and both discovery callbacks can interrupt the same step.
    func recordDiscovery(_ next: Vertex, from vertex: Vertex, at distance: Int) -> Bool {
        distances[next] = distance
        guard !cancellation.hasRunOut else { return false }
        onDiscovery(next, distance)
        guard !cancellation.hasRunOut else { return false }
        onNextLevelEdge(vertex, next)
        return !cancellation.hasRunOut
    }

    var frontier = Deque<(Vertex, Int)>()
    for source in sources {
        if cancellation.hasRunOut { return nil }
        guard distances[source] == nil else { continue }
        guard !cancellation.hasRunOut else { return nil }
        distances[source] = 0
        guard !cancellation.hasRunOut else { return nil }
        if reachedDestination(source) { return cancellation.hasRunOut ? nil : 0 }
        frontier.append((source, 0))
    }
    while !cancellation.hasRunOut, let (vertex, depth) = frontier.popFirst() {
        onExamination(vertex)
        if cancellation.hasRunOut { return nil }
        let distance = depth + 1
        for entry in entries(vertex) {
            if cancellation.hasRunOut { return nil }
            guard let next = project(entry) else { continue }
            if cancellation.hasRunOut { return nil }
            let known = distances[next]
            guard !cancellation.hasRunOut else { return nil }
            if let known {
                if known == distance { onNextLevelEdge(vertex, next) }
                continue
            }
            guard allowingStep(vertex, next) else { continue }
            guard !cancellation.hasRunOut, recordDiscovery(next, from: vertex, at: distance) else { return nil }
            if reachedDestination(next) { return cancellation.hasRunOut ? nil : distance }
            frontier.append((next, distance))
        }
    }
    return nil
}

extension BreadthFirstSearch.Result: BreadthFirstVisit {}

extension Sequence {
    /// Writes each breadth-first visit's hop count into a caller-owned map.
    /// Vertices the search never visits keep their previous values.
    @inlinable
    public func recordDepths<Map: MutablePropertyMap>(in distances: inout Map)
    where Element: BreadthFirstVisit<Map.Key>, Map.Value == Int? {
        for visit in self {
            distances[visit.currentVertex] = Int(visit.depth())
        }
    }
}

extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm {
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
        for visit in search(from: source, in: graph, observation: observation) {
            guard !graph.hasRunOut else { return nil }
            if isGoal(visit.currentVertex) {
                guard !graph.hasRunOut else { return nil }
                let depth = Int(visit.depth())
                return graph.hasRunOut ? nil : depth
            }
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
            func record(allowingStep: (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Bool {
                if let rows, SearchRows<Graph>.needsReplay {
                    let cancellation = GraphCancellation(Graph.self)
                    breadthFirstDistances(
                        fromAnyOf: CollectionOfOne(source),
                        storingIn: &distances,
                        entries: { rows.edges(of: $0, in: graph, cancellation: cancellation) },
                        project: { graph.destination(of: $0) },
                        cancellation: GraphCancellation(Graph.self),
                        allowingStep: allowingStep
                    )
                } else {
                    graph.recordDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances, allowingStep: allowingStep)
                }
                return !graph.hasRunOut
            }

            switch policy {
                case nil: return record { _, _ in true }
                case .endpoints(let allows): return record(allowingStep: allows)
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
