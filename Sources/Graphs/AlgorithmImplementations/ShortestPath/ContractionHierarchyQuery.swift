#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    extension ContractionHierarchy {

        // MARK: - CH Edge (augmented graph edge representation)

        /// An edge in the augmented graph: either an original edge or a virtual shortcut.
        @usableFromInline
        enum CHEdge {
            case original(Int)
            case shortcut(from: Vertex, Shortcut)
        }

        // MARK: - Priority Queue Item

        @usableFromInline
        struct CHQueryItem: Comparable {
            @usableFromInline let cost: Weight
            @usableFromInline let vertex: Vertex
            @usableFromInline let isForward: Bool

            @inlinable
            init(cost: Weight, vertex: Vertex, isForward: Bool) {
                self.cost = cost
                self.vertex = vertex
                self.isForward = isForward
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.cost < rhs.cost }
            @inlinable
            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.cost == rhs.cost
            }
        }

        // MARK: - Query

        /// Finds the shortest path from `source` to `destination` using the contraction hierarchy.
        ///
        /// Runs upward-restricted bidirectional Dijkstra on the augmented graph, then unpacks
        /// any shortcut edges into original graph edges before returning.
        ///
        /// If regrouping floating-point costs could introduce rounding, the query
        /// follows original arcs in travel order using only the captured rows.
        ///
        /// - Complexity: The search examines upward routes in both directions or,
        ///   for the forward fallback, up to all original outgoing arcs. Each
        ///   improvement adds a priority queue entry. Unpacking also scans the stored
        ///   outgoing rows to choose the cheapest original edges for shortcut segments.
        /// - Returns: The shortest path in terms of original graph edges, or `nil` if unreachable or cancelled.
        @inlinable
        public func shortestPath(from source: Vertex, to destination: Vertex) -> GraphPath<Vertex, Edge>? {
            guard isComplete, !input.cancellation.hasRunOut else { return nil }
            guard source != destination else {
                guard !input.cancellation.hasRunOut else { return nil }
                return GraphPath(source: source, destination: destination, vertices: [source], edges: [])
            }

            var forward: [Vertex: CHEdge]? = [:]
            var backward: [Vertex: CHEdge]? = [:]
            guard let meeting = query(from: source, to: destination, forward: &forward, backward: &backward) else { return nil }
            return buildPath(
                from: source,
                to: destination,
                meetingVertex: meeting.vertex,
                fwdPred: forward ?? [:],
                bwdPred: backward
            )
        }

        /// Returns the cost of the shortest path from `source` to `destination`, without constructing the path.
        ///
        /// Faster than `shortestPath(from:to:)` when only the distance is needed: skips predecessor
        /// map allocation and shortcut unpacking.
        ///
        /// - Returns: The minimum cost, or `nil` if unreachable or cancelled.
        @inlinable
        public func shortestDistance(from source: Vertex, to destination: Vertex) -> Weight? {
            guard isComplete, !input.cancellation.hasRunOut else { return nil }
            guard source != destination else {
                guard !input.cancellation.hasRunOut else { return nil }
                let zero = Weight.zero
                return input.cancellation.hasRunOut ? nil : zero
            }

            var forward: [Vertex: CHEdge]?
            var backward: [Vertex: CHEdge]?
            return query(from: source, to: destination, forward: &forward, backward: &backward)?.cost
        }

        // Both searches climb the hierarchy. A nil predecessor map skips recording edges
        // for distance-only queries, including the construction of reverse shortcuts.
        @inlinable
        func query(
            from source: Vertex,
            to destination: Vertex,
            forward: inout [Vertex: CHEdge]?,
            backward: inout [Vertex: CHEdge]?
        ) -> (vertex: Vertex, cost: Weight)? {
            guard !input.cancellation.hasRunOut else { return nil }
            let forwardOnly = input.requiresForward(from: source)
            guard !input.cancellation.hasRunOut else { return nil }
            var forwardCosts = [source: Weight.zero]
            var queue = Heap<CHQueryItem>()
            queue.insert(.init(cost: .zero, vertex: source, isForward: true))
            // When costs must be added in travel order there is no second
            // frontier or meeting to track. The first minimum at the goal wins.
            if forwardOnly {
                // Nil tells path reconstruction there is no backward half to unpack.
                backward = nil
                while !input.cancellation.hasRunOut, let item = queue.popMin() {
                    guard !input.cancellation.hasRunOut else { return nil }
                    if item.vertex == destination {
                        return input.cancellation.hasRunOut ? nil : (item.vertex, item.cost)
                    }
                    guard !input.cancellation.hasRunOut, forwardCosts[item.vertex] == item.cost, !input.cancellation.hasRunOut else { continue }
                    expand(item, forwardOnly: true, costs: &forwardCosts, predecessors: &forward, queue: &queue)
                }
                return nil
            }

            guard !input.cancellation.hasRunOut else { return nil }
            var backwardCosts = [destination: Weight.zero]
            queue.insert(.init(cost: .zero, vertex: destination, isForward: false))
            var best: (vertex: Vertex, cost: Weight)?

            while !input.cancellation.hasRunOut, let item = queue.popMin() {
                guard !input.cancellation.hasRunOut else { return nil }
                if let best, item.cost >= best.cost { break }
                let vertex = item.vertex
                // Only strict improvements enter the queue, so discarding stale entries
                // settles each vertex at most once in each direction.
                let current = item.isForward ? forwardCosts[vertex] : backwardCosts[vertex]
                guard current == item.cost, !input.cancellation.hasRunOut else { continue }
                let other = item.isForward ? backwardCosts[vertex] : forwardCosts[vertex]
                if let other, !input.cancellation.hasRunOut, case .finite(let total) = Cost.finite(item.cost).addingNonnegative(other),
                    !input.cancellation.hasRunOut, best.map({ total < $0.cost }) ?? true
                {
                    best = (vertex, total)
                    // Both directions share a min-queue. No remaining nonnegative
                    // extension can improve a meeting at the current minimum.
                    if !input.cancellation.hasRunOut, total == item.cost { break }
                }
                guard !input.cancellation.hasRunOut else { return nil }
                if item.isForward {
                    expand(item, forwardOnly: false, costs: &forwardCosts, predecessors: &forward, queue: &queue)
                } else {
                    expand(item, forwardOnly: false, costs: &backwardCosts, predecessors: &backward, queue: &queue)
                }
            }
            return input.cancellation.hasRunOut ? nil : best
        }

        @inlinable
        func expand(
            _ item: CHQueryItem,
            forwardOnly: Bool,
            costs: inout [Vertex: Weight],
            predecessors: inout [Vertex: CHEdge]?,
            queue: inout Heap<CHQueryItem>
        ) {
            let vertex = item.vertex
            let level = forwardOnly ? nil : vertexLevel[vertex, default: -1]
            func relax(_ next: Vertex, weight: @autoclosure () -> Weight, edge: @autoclosure () -> CHEdge) {
                if let level, vertexLevel[next, default: -1] <= level { return }
                guard !input.cancellation.hasRunOut,
                    case .finite(let cost) = Cost.finite(item.cost).addingNonnegative(weight()),
                    !input.cancellation.hasRunOut, costs[next].map({ cost < $0 }) ?? true,
                    !input.cancellation.hasRunOut
                else { return }
                costs[next] = cost
                guard !input.cancellation.hasRunOut else { return }
                predecessors?[next] = edge()
                guard !input.cancellation.hasRunOut else { return }
                queue.insert(.init(cost: cost, vertex: next, isForward: item.isForward))
            }

            guard !input.cancellation.hasRunOut else { return }
            if item.isForward {
                for index in input.outgoing[vertex, default: []] {
                    guard !input.cancellation.hasRunOut else { return }
                    let arc = input.arcs[index]
                    relax(arc.target, weight: arc.cost, edge: .original(index))
                }
                guard !forwardOnly, !input.cancellation.hasRunOut else { return }
                for shortcut in shortcuts[vertex, default: []] {
                    guard !input.cancellation.hasRunOut else { return }
                    relax(shortcut.target, weight: shortcut.weight, edge: .shortcut(from: vertex, shortcut))
                }
            } else {
                for index in input.incoming[vertex, default: []] {
                    guard !input.cancellation.hasRunOut else { return }
                    let arc = input.arcs[index]
                    relax(arc.source, weight: arc.cost, edge: .original(index))
                }
                guard !input.cancellation.hasRunOut else { return }
                for shortcut in shortcutsByTarget[vertex, default: []] {
                    guard !input.cancellation.hasRunOut else { return }
                    relax(
                        shortcut.source,
                        weight: shortcut.weight,
                        edge: .shortcut(from: shortcut.source, Shortcut(target: vertex, weight: shortcut.weight, via: shortcut.via))
                    )
                }
            }
        }
    }
#endif
