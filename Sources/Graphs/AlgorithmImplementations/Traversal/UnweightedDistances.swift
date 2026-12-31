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
        fromAnyOf(CollectionOfOne(source)).shortestDistances(storingIn: &distances)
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

    /// Returns the supplied map with the hop count to each reached vertex.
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

extension MultiSourceQueries where Base.VertexDescriptor: Hashable {
    /// Returns the fewest edges from any source to the destination.
    ///
    /// Each edge counts as one step, regardless of its stored value.
    /// One breadth-first search stops when it discovers the destination. If the
    /// destination is a source, the search returns zero without reading later
    /// sources. Empty sources and unreachable destinations return nil.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance(to destination: Base.VertexDescriptor) -> Int? {
        var distances = SparsePropertyMap<Base.VertexDescriptor, Int>()
        return shortestDistance(to: destination, storingIn: &distances)
    }

    /// Counts edges from the nearest source to any matching vertex, ignoring stored costs.
    ///
    /// Tests each distinct source before following edges. A matching source returns
    /// zero without reading later sources. The search stops at the first matching
    /// discovery and returns nil for empty sources or unreachable goals.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance(until isGoal: (Base.VertexDescriptor) -> Bool) -> Int? {
        var distances = SparsePropertyMap<Base.VertexDescriptor, Int>()
        return graph.recordNearestDistances(fromAnyOf: sources, storingIn: &distances, until: isGoal)
    }

    /// Returns the minimum number of outgoing edges from any source to each reachable vertex.
    ///
    /// Each distinct source has distance zero. An empty source sequence produces an empty dictionary.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistances() -> [Base.VertexDescriptor: Int] {
        var distances = SparsePropertyMap<Base.VertexDescriptor, Int>()
        shortestDistances(storingIn: &distances)
        return distances.values
    }
}

extension MultiSourceQueries {
    /// Records minimum hop counts in the caller's initially nil map until the destination is discovered.
    ///
    /// The destination's distance is recorded before returning. If it is a source,
    /// later sources are left unread. Otherwise every distinct source starts at zero
    /// before the search follows any edges. Empty sources leave the map untouched.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<Base.VertexDescriptor, Int?>>(
        to destination: Base.VertexDescriptor,
        storingIn distances: inout Map
    ) -> Int? where Base.VertexDescriptor: Equatable {
        shortestDistance(until: { $0 == destination }, storingIn: &distances)
    }

    /// Counts hops from the nearest source to any matching vertex.
    ///
    /// Supply a map containing nil for every vertex. The search records each distance
    /// before testing the vertex. It tests distinct sources at zero before following edges.
    /// A matching source leaves later sources unread. Empty sources, unreachable goals
    /// and interrupted searches return nil. Entries already recorded remain in the map.
    @inlinable
    public func shortestDistance<Map: MutablePropertyMap<Base.VertexDescriptor, Int?>>(
        until isGoal: (Base.VertexDescriptor) -> Bool,
        storingIn distances: inout Map
    ) -> Int? {
        graph.recordNearestDistances(fromAnyOf: sources, storingIn: &distances, until: isGoal)
    }

    /// Writes minimum hop counts from any of the sources into the caller's initially nil map.
    ///
    /// Seeds every distinct source at depth zero before following outgoing edges. Each reachable
    /// vertex is expanded once. An empty source sequence leaves the map untouched.
    /// - Complexity: O(S + V + E) time for S source entries and V vertices and E edges reached,
    ///   assuming constant-time map and graph access, with O(V) additional queue space.
    @inlinable
    public func shortestDistances<Map: MutablePropertyMap<Base.VertexDescriptor, Int?>>(
        storingIn distances: inout Map
    ) {
        graph.recordNearestDistances(fromAnyOf: sources, storingIn: &distances)
    }
}
