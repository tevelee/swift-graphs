#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension IncrementalPathAlgorithm {
    /// D* Lite keeps the goal fixed. Use `moveStart(to:)` on the planner.
    /// Requires incoming and outgoing edges.
    ///
    /// Estimate the cost from the moving start to each vertex. Supply a nonnegative,
    /// consistent lower bound, zero at identity, valid after all cost changes.
    @inlinable
    public static func dStarLite<G, W>(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) -> Self
    where Self == DStarLite<G, W> {
        .init(weight: weight, heuristic: heuristic)
    }

    /// Uses stored costs and keeps the goal fixed. Use `moveStart(to:)` on the planner.
    /// Requires incoming and outgoing edges.
    ///
    /// Equivalent to passing `weight: .value`.
    @_disfavoredOverload
    @inlinable
    public static func dStarLite<G: EdgeValuedGraph>(heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> G.Payload.Distance)? = nil) -> Self
    where Self == DStarLite<G, G.Payload>, G.Payload: NonnegativeWeight {
        .init(weight: .value, heuristic: heuristic)
    }
}

/// A reverse incremental search. Observers receive vertices whose distances are repaired.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct DStarLite<G: BidirectionalGraph, W: NonnegativeWeight>: IncrementalPathAlgorithm
where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    public typealias Graph = G
    public typealias Event = RouteSearchEvent<G.VertexDescriptor>
    @usableFromInline let weight: CostDefinition<G, W>
    @usableFromInline let heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)?

    /// Configures the original costs of traversable edges.
    @inlinable
    public init(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) {
        self.weight = weight
        self.heuristic = heuristic
    }

    /// Shares previously computed suffixes between starts and repairs only inconsistent labels.
    @inlinable
    public func planner(
        from start: G.VertexDescriptor,
        to goal: G.VertexDescriptor,
        in graph: G,
        observation: AlgorithmObservation<Event>?
    ) -> DStarLitePlanner<G, W> {
        DStarLitePlanner(start: start, goal: goal, graph: graph, weight: weight, heuristic: heuristic, observation: observation)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    /// A single mutable planning session. Keep topology and base costs stable, use one
    /// execution context and do not call the planner from its observation callbacks.
    /// Hop counts break ties so
    /// even a zero-cost cycle cannot support an obsolete distance after a closure.
    /// Reverse accumulation requires associative addition. If floating-point costs could
    /// round differently, the session switches to cached forward Dijkstra searches.
    public final class DStarLitePlanner<G: BidirectionalGraph, W: NonnegativeWeight> where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        /// Vertex in the original graph.
        public typealias Vertex = G.VertexDescriptor
        /// Edge in the original graph.
        public typealias Edge = G.EdgeDescriptor

        @usableFromInline
        struct Rank: Comparable {
            @usableFromInline let cost: W.Distance
            @usableFromInline let hops: Int

            @inlinable
            init(cost: W.Distance, hops: Int) {
                self.cost = cost
                self.hops = hops
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.cost == rhs.cost ? lhs.hops < rhs.hops : lhs.cost < rhs.cost
            }
        }

        // The best edge can change while the cost and hop count stay equal.
        @usableFromInline
        struct Offer {
            @usableFromInline let rank: Rank
            @usableFromInline let successor: Edge?

            @inlinable
            init(rank: Rank, successor: Edge?) {
                self.rank = rank
                self.successor = successor
            }
        }

        @usableFromInline var start: Vertex
        @usableFromInline let goal: Vertex
        @usableFromInline let graph: G
        // Repairs revisit both directions, and a switch to forward search can
        // occur after reverse repair has already consumed an outgoing row.
        @usableFromInline let retainedRows: MemoizedGraph<G>?
        @usableFromInline let cancellation = GraphCancellation(G.self)
        @usableFromInline let weight: CostDefinition<G, W>
        @usableFromInline let observation: AlgorithmObservation<RouteSearchEvent<Vertex>>?
        @usableFromInline var overrides: [Edge: Cost<W.Distance>] = [:]
        @usableFromInline var changed: Set<Vertex> = []
        @usableFromInline var distances: [Vertex: Rank] = [:]
        @usableFromInline var lookahead: [Vertex: Offer] = [:]
        @usableFromInline var precision = ReverseSumPrecision()
        @usableFromInline let checksPrecision: Bool
        @usableFromInline
        typealias ForwardRoute = (path: GraphPath<Vertex, Edge>, cost: W.Distance)
        // A completed search can have no route. Cancellation leaves no entry.
        @usableFromInline var forwardResult: (source: Vertex, route: ForwardRoute?)?
        @usableFromInline
        struct Key: Comparable {
            @usableFromInline let estimate: Cost<W.Distance>
            @usableFromInline let rank: Rank

            @inlinable
            init(estimate: Cost<W.Distance>, rank: Rank) {
                self.estimate = estimate
                self.rank = rank
            }

            @inlinable
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.estimate == rhs.estimate ? lhs.rank < rhs.rank : lhs.estimate < rhs.estimate }
        }
        @usableFromInline let heuristic: ((Vertex, Vertex) -> W.Distance)?
        @usableFromInline var queue = HeapFrontier<Vertex, Key>()

        @inlinable
        init(
            start: Vertex,
            goal: Vertex,
            graph: G,
            weight: CostDefinition<G, W>,
            heuristic: ((Vertex, Vertex) -> W.Distance)?,
            observation: AlgorithmObservation<RouteSearchEvent<Vertex>>?,
            accumulatingForward: Bool = false
        ) {
            // LPA* reverses the graph, so its repairs already add costs in travel order.
            // Rounded lower bounds can invalidate the termination test in either direction.
            let floating = W.Distance.self is any FloatingPoint.Type
            self.checksPrecision = floating && !accumulatingForward
            self.heuristic = floating ? nil : heuristic
            self.start = start
            self.goal = goal
            self.graph = graph
            retainedRows = Self.rowsToRetain(from: graph)
            self.weight = weight
            self.observation = observation
            changed.insert(goal)
        }

        // Not inlinable: the check on an internal protocol cannot appear in inlinable code.
        @usableFromInline
        static func rowsToRetain(from graph: G) -> MemoizedGraph<G>? {
            G.self is any RepeatableIncidenceRows.Type ? nil : graph.memoized()
        }

        /// Changes the origin without discarding already repaired distances.
        /// With a heuristic, recomputes priorities for the remaining frontier.
        @inlinable
        public func moveStart(to vertex: Vertex) {
            guard start != vertex else { return }
            start = vertex
            guard heuristic != nil else { return }
            var pending = Set<Vertex>()
            while !cancellation.hasRunOut, let entry = queue.pop() { pending.insert(entry.vertex) }
            for v in pending {
                if cancellation.hasRunOut { break }
                enqueueIfInconsistent(v, offer: lookahead[v]?.rank)
            }
            // A partially rebuilt queue can omit the only route from the new start.
            if cancellation.hasRunOut { resetRepair() }
        }

        /// Changes one directed edge, or blocks it with nil. Multiple edits are batched until the next query.
        @inlinable
        public func setCost(_ cost: W?, for edge: Edge) {
            overrides[edge] = cost.map { .finite($0.distance) } ?? .infinite
            invalidateRoutes(using: edge)
        }

        /// Discards an override and returns to the original edge cost.
        @inlinable
        public func restoreCost(for edge: Edge) {
            overrides[edge] = nil
            invalidateRoutes(using: edge)
        }

        @inlinable
        func invalidateRoutes(using edge: Edge) {
            if !cancellation.hasRunOut, let source = graph.source(of: edge) {
                changed.insert(source)
            } else if cancellation.hasRunOut {
                // A cancelled view may hide the endpoint. Keep the edit and rebuild on the next query.
                resetRepair()
            }
        }

        /// Repairs the search as far as the current start. Nil indicates no representable route or cancellation.
        @inlinable
        public func distance() -> W.Distance? { repairedRank()?.cost }

        @inlinable
        func repairedRank() -> Rank? {
            guard !cancellation.hasRunOut else { return nil }
            if let retainedRows { return repairedRank(in: retainedRows) }
            return repairedRank(in: graph)
        }

        @inlinable
        func repairedRank<Input: BidirectionalGraph>(in rows: Input) -> Rank?
        where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
            if !precision.requiresForward { repair(in: rows) }
            guard !cancellation.hasRunOut else { return nil }
            if precision.requiresForward {
                guard let route = forwardRoute(in: rows) else { return nil }
                return Rank(cost: route.cost, hops: route.path.edges.count)
            }
            let rank = distances[start]
            return cancellation.hasRunOut ? nil : rank
        }

        /// Repairs affected costs and follows the best successor at each step.
        @inlinable
        public func path() -> GraphPath<Vertex, Edge>? {
            guard let rank = repairedRank() else { return nil }
            if precision.requiresForward { return forwardResult?.route?.path }
            var vertices = [start]
            var edges: [Edge] = []
            var vertex = start
            while vertex != goal {
                guard edges.count < rank.hops, !cancellation.hasRunOut else { return nil }
                guard let edge = lookahead[vertex]?.successor, let next = graph.destination(of: edge) else { return nil }
                edges.append(edge)
                vertices.append(next)
                vertex = next
            }
            guard !cancellation.hasRunOut else { return nil }
            return GraphPath(source: start, destination: goal, vertices: vertices, edges: edges)
        }

        // Floating-point addition can round differently when edges are summed from
        // the goal. Accumulate in travel order, including for overridden costs.
        @inlinable
        func forwardRoute<Input: IncidenceGraph<Vertex, Edge>>(in rows: Input) -> ForwardRoute? {
            if changed.isEmpty, let cached = forwardResult {
                let matches = cached.source == start
                guard !cancellation.hasRunOut else { return nil }
                if matches { return cached.route }
            }
            forwardResult = nil
            changed.removeAll()
            let open = rows.filterEdges { [overrides] in overrides[$0] != .infinite }
            let cost = CostDefinition<FilteredGraphView<Input>, Nonnegative<W.Distance>> { [overrides, weight, graph] edge, _ in
                if case .finite(let value) = overrides[edge] { return Nonnegative(value) }
                return Nonnegative(weight.costToExplore(edge, graph).distance)
            }
            for visit in open.search(from: start, using: .dijkstra(weight: cost)) {
                observation?.receive(.vertexExamined(visit.currentVertex))
                if visit.currentVertex == goal {
                    guard !cancellation.hasRunOut, let path = visit.recordedPath(to: goal, in: open) else { return nil }
                    let route = (path, visit.currentDistance())
                    guard !cancellation.hasRunOut else { return nil }
                    forwardResult = (start, route)
                    return route
                }
            }
            if !cancellation.hasRunOut { forwardResult = (start, nil) }
            return nil
        }

        @inlinable
        func key(_ vertex: Vertex, offer: Rank?) -> Key? {
            guard let rank = inconsistentRank(distances[vertex], offer) else { return nil }
            let estimate: W.Distance
            if let heuristic {
                guard !cancellation.hasRunOut else { return nil }
                estimate = heuristic(start, vertex)
                guard !cancellation.hasRunOut else { return nil }
            } else {
                estimate = .zero
            }
            precondition(estimate >= .zero)
            return Key(estimate: Cost.finite(rank.cost).addingNonnegative(estimate), rank: rank)
        }

        @inlinable
        func inconsistentRank(_ old: Rank?, _ offer: Rank?) -> Rank? {
            guard old != offer else { return nil }
            if let old, let offer { return min(old, offer) }
            return old ?? offer
        }

        @inlinable
        func update(_ vertex: Vertex, in rows: some IncidenceGraph<Vertex, Edge>) {
            guard !cancellation.hasRunOut else { return }
            let offer: Offer?
            if vertex == goal {
                offer = Offer(rank: Rank(cost: .zero, hops: 0), successor: nil)
            } else {
                var best: Offer?
                for edge in rows.outgoingEdges(of: vertex) {
                    // A buffered row can outlive cancellation in an endpoint or cost callback.
                    guard !cancellation.hasRunOut else { return }
                    guard let next = graph.destination(of: edge), let suffix = distances[next] else { continue }
                    guard !cancellation.hasRunOut else { return }
                    let cost = overrides[edge] ?? .finite(weight.costToExplore(edge, graph).distance)
                    guard !cancellation.hasRunOut else { return }
                    guard case .finite(let total) = cost.addingNonnegative(suffix.cost) else { continue }
                    if checksPrecision, case .finite(let value) = cost {
                        precision.record(value, total: .finite(total))
                        if precision.requiresForward { return }
                    }
                    let candidate = Rank(cost: total, hops: suffix.hops + 1)
                    if let best, best.rank <= candidate { continue }
                    best = Offer(rank: candidate, successor: edge)
                }
                offer = best
            }
            lookahead[vertex] = offer
            enqueueIfInconsistent(vertex, offer: offer?.rank)
        }

        @inlinable
        func enqueueIfInconsistent(_ vertex: Vertex, offer: Rank?) {
            if let priority = key(vertex, offer: offer) { queue.insert(vertex, at: priority) }
        }

        @inlinable
        func repair<Input: BidirectionalGraph>(in rows: Input)
        where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
            for vertex in changed {
                update(vertex, in: rows)
                if precision.requiresForward { return }
            }
            changed.removeAll()
            while !cancellation.hasRunOut, let (vertex, priority) = queue.pop() {
                let offer = lookahead[vertex]?.rank
                guard key(vertex, offer: offer) == priority else { continue }
                if let bound = distances[start], lookahead[start]?.rank == bound, Key(estimate: .finite(bound.cost), rank: bound) <= priority {
                    queue.insert(vertex, at: priority)
                    break
                }
                observation?.receive(.vertexExamined(vertex))
                if cancellation.hasRunOut { break }
                if let offer, offer == priority.rank {
                    distances[vertex] = offer
                } else {
                    // Invalidating this distance leaves the alternatives unchanged
                    // unless a self-loop uses it. The predecessor pass handles that
                    // loop before the next pop, which rejects any obsolete priority.
                    distances[vertex] = nil
                    enqueueIfInconsistent(vertex, offer: offer)
                }
                // Each update already considers every parallel edge. Keep the first
                // predecessor inline so a single neighbor needs no set allocation.
                var first: Vertex?
                var others: Set<Vertex> = []
                for edge in rows.incomingEdges(of: vertex) {
                    if cancellation.hasRunOut { break }
                    guard let previous = graph.source(of: edge) else { continue }
                    if let first {
                        guard previous != first, others.insert(previous).inserted else { continue }
                    } else {
                        first = previous
                    }
                    // Crossing an edge adds a hop and cannot lower the cost. An
                    // offer already as good as this rank neither uses the invalidated
                    // label nor improves through the new one. Reverse floating-point
                    // sums still need the precision check on losing alternatives.
                    if priority.rank.hops > 0, !checksPrecision, let current = lookahead[previous], current.rank <= priority.rank { continue }
                    update(previous, in: rows)
                    if precision.requiresForward { return }
                }
            }
            if cancellation.hasRunOut { resetRepair() }
        }

        // Keep the selected endpoint and edge overrides for the next query.
        @inlinable
        func resetRepair() {
            distances.removeAll()
            lookahead.removeAll()
            queue = .init()
            changed = [goal]
        }
    }
#endif
