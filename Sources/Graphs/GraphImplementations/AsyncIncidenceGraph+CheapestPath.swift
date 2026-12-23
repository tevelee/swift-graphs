#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    extension AsyncIncidenceGraph {
        /// Returns the cheapest path to a destination, or nil if it is out of reach.
        ///
        /// ```swift
        /// let route = try await roads.shortestPath(from: home, to: office, weight: { $0.minutes })
        /// ```
        ///
        /// The search follows Dijkstra's algorithm. It loads the vertices closest to the source first and never loads one that costs more
        /// than the best path it knows. With a heuristic it follows the A* algorithm, which also skips vertices in the wrong direction:
        ///
        /// ```swift
        /// let route = try await roads.shortestPath(
        ///     from: home, to: office, weight: { $0.meters }, heuristic: { straightLine($0, office) }
        /// )
        /// ```
        ///
        /// The search loads a vertex once. When it knows the path, it cancels the other loads and waits for them to end. A load that throws
        /// ends the search only if its vertex could be on a cheaper path.
        ///
        /// - Parameters:
        ///   - source: The vertex to start from.
        ///   - destination: The vertex to find.
        ///   - weight: The cost of an edge. If its type can hold negative values, like `Double`, wrap it: `{ Nonnegative($0.hours) }`.
        ///   - heuristic: An estimate of the cost from a vertex to the destination. It must never be more than the actual cost, or the path
        ///     might not be the cheapest.
        ///   - maximumCost: The largest cost the path can have. There is no limit by default, so an endless graph needs one if the
        ///     destination can be out of reach.
        ///   - maxConcurrentLoads: The largest number of vertices to load at once, at least one. With one, the search never loads ahead.
        /// - Returns: The path, or nil.
        /// - Throws: The error from the function that loads the edges, or `CancellationError`.
        public func shortestPath<Weight: NonnegativeWeight>(
            from source: Vertex,
            to destination: Vertex,
            weight: @Sendable (Edge) -> Weight,
            heuristic: (@Sendable (Vertex) -> Weight.Distance)? = nil,
            maximumCost: Weight.Distance? = nil,
            maxConcurrentLoads: Int = 4
        ) async throws -> Path<Vertex, Edge>? {
            try await shortestPath(
                from: source,
                until: { $0 == destination },
                weight: weight,
                heuristic: heuristic,
                maximumCost: maximumCost,
                maxConcurrentLoads: maxConcurrentLoads
            )
        }

        /// Returns the cheapest path to a vertex that matches a condition, or nil if none is within reach.
        ///
        /// It searches like ``shortestPath(from:to:weight:heuristic:maximumCost:maxConcurrentLoads:)``.
        ///
        /// - Parameters:
        ///   - source: The vertex to start from. If it matches, the path has no edges.
        ///   - condition: Whether a vertex is a destination.
        ///   - weight: The cost of an edge. If its type can hold negative values, like `Double`, wrap it: `{ Nonnegative($0.hours) }`.
        ///   - heuristic: An estimate of the cost from a vertex to the closest destination, never more than the actual cost.
        ///   - maximumCost: The largest cost the path can have.
        ///   - maxConcurrentLoads: The largest number of vertices to load at once, at least one.
        /// - Returns: The path, or nil.
        /// - Throws: The error from the function that loads the edges, or `CancellationError`.
        public func shortestPath<Weight: NonnegativeWeight>(
            from source: Vertex,
            until condition: @Sendable (Vertex) -> Bool,
            weight: @Sendable (Edge) -> Weight,
            heuristic: (@Sendable (Vertex) -> Weight.Distance)? = nil,
            maximumCost: Weight.Distance? = nil,
            maxConcurrentLoads: Int = 4
        ) async throws -> Path<Vertex, Edge>? {
            precondition(maxConcurrentLoads > 0, "At least one vertex must be able to load")
            if let maximumCost { precondition(maximumCost >= .zero, "The maximum cost cannot be negative") }

            return try await withThrowingTaskGroup(of: LoadedEdges<Vertex, Edge>.self) { group in
                defer { group.cancelAll() }
                var frontier = CheapestFirstFrontier<Vertex, Edge, Weight.Distance>()
                var loaded: [Vertex: Result<[Edge], any Error>] = [:]
                var requested: Set<Vertex> = []
                var loading = 0

                frontier.offer(source, at: .zero, via: nil, priority: .zero, isGoal: condition(source))
                while let nearest = frontier.nearest() {
                    try Task.checkCancellation()
                    if nearest.isGoal { return frontier.path(from: source, to: nearest.vertex) }

                    if let edges = loaded[nearest.vertex] {
                        frontier.removeNearest()
                        for edge in try edges.get() {
                            let next = edge.destination
                            guard case .finite(let total) = Cost.finite(nearest.distance).addingNonnegative(weight(edge).distance) else { continue }
                            if let maximumCost, total > maximumCost { continue }
                            guard frontier.improves(next, with: total) else { continue }
                            let isGoal = condition(next)
                            var priority = total
                            if let heuristic, !isGoal { priority = aStarPriority(total, heuristic(next)) }
                            frontier.offer(next, at: total, via: edge, priority: priority, isGoal: isGoal)
                        }
                        continue
                    }

                    for vertex in frontier.verticesToLoad(limit: maxConcurrentLoads) where loading < maxConcurrentLoads {
                        guard requested.insert(vertex).inserted else { continue }
                        loading += 1
                        group.addTask { [edgeProvider] in
                            // A failed load does not matter if the search ends before it gets to this vertex.
                            do {
                                return LoadedEdges(vertex: vertex, edges: .success(try await edgeProvider(vertex)))
                            } catch {
                                return LoadedEdges(vertex: vertex, edges: .failure(error))
                            }
                        }
                    }
                    guard let load = try await group.next() else { return nil }
                    loading -= 1
                    loaded[load.vertex] = load.edges
                }
                return nil
            }
        }
    }

    private struct LoadedEdges<Vertex: Sendable, Edge: Sendable>: Sendable {
        let vertex: Vertex
        let edges: Result<[Edge], any Error>
    }

    /// The vertices a cheapest-path search has discovered, and the best known route to each.
    private struct CheapestFirstFrontier<Vertex: Hashable, Edge: EdgeProtocol<Vertex>, Distance: AdditiveArithmetic & Comparable> {
        struct Entry: Comparable {
            let vertex: Vertex
            let distance: Distance
            let priority: Distance
            let isGoal: Bool
            let order: Int

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.order == rhs.order }

            /// Equal priorities go to a goal first, then to the earlier discovery, so the path does not depend on which load finishes first.
            static func < (lhs: Self, rhs: Self) -> Bool {
                if lhs.priority != rhs.priority { return lhs.priority < rhs.priority }
                if lhs.isGoal != rhs.isGoal { return lhs.isGoal }
                return lhs.order < rhs.order
            }
        }

        private var queue = Heap<Entry>()
        private var offers = 0
        private var distances: [Vertex: Distance] = [:]
        private var predecessors: [Vertex: Edge] = [:]

        func improves(_ vertex: Vertex, with distance: Distance) -> Bool {
            distances[vertex].map { distance < $0 } ?? true
        }

        /// Records a cheaper route. A vertex the search has already left can come back this way if the heuristic is uneven.
        mutating func offer(_ vertex: Vertex, at distance: Distance, via edge: Edge?, priority: Distance, isGoal: Bool) {
            distances[vertex] = distance
            predecessors[vertex] = edge
            queue.insert(Entry(vertex: vertex, distance: distance, priority: priority, isGoal: isGoal, order: offers))
            offers += 1
        }

        /// The next vertex to visit. Drops entries that a cheaper route has replaced.
        mutating func nearest() -> Entry? {
            while let entry = queue.popMin() {
                guard entry.distance == distances[entry.vertex] else { continue }
                queue.insert(entry)
                return entry
            }
            return nil
        }

        mutating func removeNearest() {
            queue.removeMin()
        }

        /// The next vertices to visit, up to the first goal. The search ends there, so nothing behind it needs to load.
        mutating func verticesToLoad(limit: Int) -> [Vertex] {
            var entries: [Entry] = []
            while entries.count < limit, let entry = queue.popMin() {
                guard entry.distance == distances[entry.vertex] else { continue }
                entries.append(entry)
                if entry.isGoal { break }
            }
            queue.insert(contentsOf: entries)
            return entries.filter { !$0.isGoal }.map(\.vertex)
        }

        func path(from source: Vertex, to destination: Vertex) -> Path<Vertex, Edge> {
            var edges: [Edge] = []
            var vertex = destination
            while let edge = predecessors[vertex] {
                edges.append(edge)
                vertex = edge.source
            }
            edges.reverse()
            return Path(source: source, destination: destination, vertices: [source] + edges.map(\.destination), edges: edges)
        }
    }
#endif
