import DequeModule

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum number of edges from the source to the destination, or nil if it is unreachable.
    /// Omitting a weight counts edges even when the graph stores a cost on each edge.
    /// Both endpoints must be vertices of the graph. A vertex is zero edges from itself.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance(from source: VertexDescriptor, to destination: VertexDescriptor) -> Int? {
        guard !hasRunOut else { return nil }
        if source == destination { return hasRunOut ? nil : 0 }
        var distances = SparsePropertyMap<VertexDescriptor, Int>()
        return shortestDistance(from: source, to: destination, storingIn: &distances)
    }

    /// Counts edges to the nearest vertex that satisfies the predicate, ignoring stored costs.
    ///
    /// The search tests the source first, then each new vertex on discovery.
    /// A matching source has distance zero. Returns nil if no match is reachable.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance(from source: VertexDescriptor, until isGoal: (VertexDescriptor) -> Bool) -> Int? {
        shortestDistance(from: source, until: isGoal, using: .bfs())
    }

    /// Returns the minimum number of edges from the source to each reachable vertex.
    ///
    /// Each edge counts as one step, regardless of its stored value.
    /// The source has distance zero. Vertices outside its reachable component have no entry.
    /// - Complexity: O(V + E) time and O(V) space over the reachable vertices and edges.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistances(from source: VertexDescriptor) -> [VertexDescriptor: Int] {
        var distances = SparsePropertyMap<VertexDescriptor, Int>()
        shortestDistances(from: source, storingIn: &distances)
        return distances.values
    }
}

extension IncidenceGraph {
    /// Returns the minimum number of edges, stopping when the destination is first discovered.
    /// The map records zero at the source, even when it is the destination.
    /// The map must initially contain nil at every vertex, including the source.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where VertexDescriptor: Equatable {
        shortestDistance(from: source, until: { $0 == destination }, storingIn: &distances)
    }

    /// Counts hops to the first matching vertex discovered by breadth-first search.
    ///
    /// Supply a map containing nil for every vertex. Its keys identify visited vertices,
    /// so the vertex descriptor needs neither equality nor hashing. The search records
    /// each distance before testing the vertex, starting with zero at the source.
    /// Returns nil if no match is reachable or cancellation interrupts the search.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        from source: VertexDescriptor,
        until isGoal: (VertexDescriptor) -> Bool,
        storingIn distances: inout Map
    ) -> Int? {
        recordDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances, until: isGoal)
    }

    /// Records minimum edge counts in a vertex property map, such as a grid's vertex map.
    /// Breadth-first search uses this map to track visited vertices, so the vertex descriptor
    /// can be non-hashable. Supply a map containing nil for every vertex.
    /// Unreachable vertices keep that value.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        from source: VertexDescriptor,
        storingIn distances: inout Map
    ) {
        recordNearestDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances)
    }

    /// Stop pulling even a single-pass source sequence when a map access cancels the search.
    @inlinable
    @discardableResult
    func recordNearestDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: inout Map,
        until isGoal: (VertexDescriptor) -> Bool = { _ in false }
    ) -> Int? {
        let cancellation = GraphCancellation(Self.self)
        if cancellation.enabled {
            return recordDistances(fromAnyOf: cancellation.elements(sources), storingIn: &distances, until: isGoal)
        }
        return recordDistances(fromAnyOf: sources, storingIn: &distances, until: isGoal)
    }

    /// Records a distance on first discovery, optionally stopping at the first goal.
    @inlinable
    @discardableResult
    func recordDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: inout Map,
        allowingStep: ((VertexDescriptor, VertexDescriptor) -> Bool)? = nil,
        until reachedDestination: (VertexDescriptor) -> Bool = { _ in false }
    ) -> Int? {
        func record<Edges: Sequence<EdgeDescriptor>>(_ entries: (VertexDescriptor) -> Edges) -> Int? {
            breadthFirstDistances(
                fromAnyOf: sources,
                storingIn: &distances,
                entries: entries,
                project: { destination(of: $0) },
                cancellation: GraphCancellation(Self.self),
                allowingStep: allowingStep,
                until: reachedDestination
            )
        }
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            if let rows = contiguousOutgoingRows() { return record(rows) }
        #endif
        return record { outgoingEdges(of: $0) }
    }
}

/// Project outgoing edges or precomputed neighbors inside the loop to avoid
/// allocating a lazy adapter per vertex. The distance map tracks discoveries
/// and can span several connected components. Examination, discovery and level-edge hooks
/// return false to stop. Only installed hooks need to poll around their callbacks.
@inlinable
@inline(__always)
@discardableResult
func breadthFirstDistances<Vertex, Entries: Sequence, Map: MutablePropertyMap<Vertex, Int?>>(
    fromAnyOf sources: some Sequence<Vertex>,
    storingIn distances: inout Map,
    entries: (Vertex) -> Entries,
    project: (Entries.Element) -> Vertex?,
    cancellation: GraphCancellation,
    allowingStep: ((Vertex, Vertex) -> Bool)? = nil,
    onDiscovery: (Vertex, Int) -> Bool = { _, _ in true },
    onExamination: (Vertex) -> Bool = { _ in true },
    onNextLevelEdge: (Vertex, Vertex) -> Bool = { _, _ in true },
    until reachedDestination: (Vertex) -> Bool = { _ in false }
) -> Int? {
    var frontier: Deque<(Vertex, Int)> = emptyQueue()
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
        guard onExamination(vertex) else { return nil }
        let distance = depth + 1
        for entry in entries(vertex) {
            if cancellation.hasRunOut { return nil }
            guard let next = project(entry) else { continue }
            if cancellation.hasRunOut { return nil }
            if let known = distances[next] {
                if known == distance, !onNextLevelEdge(vertex, next) { return nil }
                continue
            }
            guard !cancellation.hasRunOut else { return nil }
            if let allowingStep {
                guard allowingStep(vertex, next) else { continue }
                guard !cancellation.hasRunOut else { return nil }
            }
            distances[next] = distance
            guard !cancellation.hasRunOut, onDiscovery(next, distance), onNextLevelEdge(vertex, next) else { return nil }
            if reachedDestination(next) { return cancellation.hasRunOut ? nil : distance }
            frontier.append((next, distance))
        }
    }
    return nil
}

extension BreadthFirstSearchVisits.Visit: BreadthFirstVisit {}

extension Sequence {
    /// Writes each breadth-first visit's hop count into a caller-owned map.
    /// Vertices the search never visits keep their previous values.
    /// A ``SettledSearch`` on a cancellation-aware graph stops before writing
    /// a depth whose lookup was interrupted. Other sequences follow their own iteration rules.
    @inlinable
    public func recordDepths<Map: MutablePropertyMap>(in distances: inout Map)
    where Element: BreadthFirstVisit<Map.Key>, Map.Value == Int? {
        let cancellation = GraphCancellation(enabled: (Self.self as? any SettledSearch.Type)?.usesCancellableGraph ?? false)
        guard !cancellation.hasRunOut else { return }
        var iterator = makeIterator()
        cancellation.recordDepths(from: &iterator, in: &distances)
    }
}

extension GraphCancellation {
    // Reading a visit's depth can hash the vertex. Finish both reads before
    // touching caller-owned storage, and stop if a write cancels the task.
    @inlinable
    func recordDepths<I: IteratorProtocol, Map: MutablePropertyMap>(from iterator: inout I, in distances: inout Map)
    where I.Element: BreadthFirstVisit<Map.Key>, Map.Value == Int? {
        while !hasRunOut, let visit = iterator.next() {
            guard let vertex = checkedRead(visit.currentVertex), let depth = checkedRead(visit.depth()) else { return }
            distances[vertex] = depth
        }
    }
}

extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm {
    /// Counts edges to the nearest goal using breadth-first search, optionally restricted by a traversal policy.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }
}

extension BreadthFirstSearch: ShortestDistanceAlgorithm {
    /// Stops at discovery for an unobserved, unbounded search with an endpoint-only policy.
    /// With a budget or a contextual policy, tests the goal on dequeue. Observers receive
    /// the complete visit before the goal test.
    @inlinable
    public func shortestDistance(
        from source: Graph.VertexDescriptor,
        until isGoal: (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Int? {
        func distance(allowingStep: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)? = nil) -> Int? {
            var distances = SparsePropertyMap<Graph.VertexDescriptor, Int>()
            return graph.recordDistances(fromAnyOf: CollectionOfOne(source), storingIn: &distances, allowingStep: allowingStep, until: isGoal)
        }

        if observation == nil && !hasBudget {
            switch policy {
                case nil: return distance()
                case .endpoints(let allows): return distance(allowingStep: allows)
                case .contextual: break
            }
        }
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        guard let goal = iterator.firstGoal(until: isGoal) else { return nil }
        let depth = goal.depth()
        return graph.hasRunOut ? nil : depth
    }
}

extension ShortestDistancesAlgorithm {
    /// Counts edges using breadth-first search, optionally restricted by a traversal policy.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }
}

extension BreadthFirstSearch: ShortestDistancesAlgorithm {
    public typealias Distance = Int

    /// Writes the hop count to each reached vertex into the supplied empty map.
    @inlinable
    @discardableResult
    public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Int?>>(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        storingIn distances: inout Map,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        if observation == nil && !hasBudget {
            func record(allowingStep: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)? = nil) -> Bool {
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
                case nil: return record()
                case .endpoints(let allows): return record(allowingStep: allows)
                case .contextual: break
            }
        }
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        GraphCancellation(Graph.self).recordDepths(from: &iterator, in: &distances)
        return !graph.hasRunOut && iterator.exhausted
    }
}

extension IncidenceGraph {
    /// Finds the fewest edges from any source using the supplied map for discovery.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        storingIn distances: consuming Map
    ) -> Int? where VertexDescriptor: Equatable {
        var result = distances
        return shortestDistance(fromAnyOf: sources, until: { $0 == destination }, storingIn: &result)
    }

    /// Records minimum hop counts in the caller's initially nil map until the destination is discovered.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        to destination: VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where VertexDescriptor: Equatable {
        shortestDistance(fromAnyOf: sources, until: { $0 == destination }, storingIn: &distances)
    }

    /// Counts hops to the first matching vertex, recording discoveries in an initially nil map.
    /// The map identifies vertices, so the descriptors need no equality or hashing.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        until isGoal: (VertexDescriptor) -> Bool,
        storingIn distances: inout Map
    ) -> Int? {
        recordNearestDistances(fromAnyOf: sources, storingIn: &distances, until: isGoal)
    }

    /// Returns the supplied map populated with minimum hop counts from the nearest source.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: consuming Map
    ) -> Map {
        var result = distances
        recordNearestDistances(fromAnyOf: sources, storingIn: &result)
        return result
    }

    /// Writes minimum hop counts from any of the sources into the caller's initially nil map.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<VertexDescriptor, Int?>>(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        storingIn distances: inout Map
    ) {
        recordNearestDistances(fromAnyOf: sources, storingIn: &distances)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the fewest edges from any source to the destination.
    @inlinable
    public func shortestDistance(fromAnyOf sources: some Sequence<VertexDescriptor>, to destination: VertexDescriptor) -> Int? {
        var distances = SparsePropertyMap<VertexDescriptor, Int>()
        return shortestDistance(fromAnyOf: sources, to: destination, storingIn: &distances)
    }

    /// Counts hops from the nearest source to a matching vertex, ignoring stored costs.
    /// A matching source returns zero without reading later sources. Returns nil if no match is reachable.
    @inlinable
    public func shortestDistance(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        until isGoal: (VertexDescriptor) -> Bool
    ) -> Int? {
        var distances = SparsePropertyMap<VertexDescriptor, Int>()
        return shortestDistance(fromAnyOf: sources, until: isGoal, storingIn: &distances)
    }

    /// Returns the minimum number of outgoing edges from any source to each reachable vertex.
    @inlinable
    public func shortestDistances(fromAnyOf sources: some Sequence<VertexDescriptor>) -> [VertexDescriptor: Int] {
        var distances = SparsePropertyMap<VertexDescriptor, Int>()
        shortestDistances(fromAnyOf: sources, storingIn: &distances)
        return distances.values
    }

}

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
