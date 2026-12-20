#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    extension IncrementalPathAlgorithm {
        /// D* Lite estimates cost from the moving start to each vertex. Supply a nonnegative,
        /// consistent lower bound, zero at identity, valid after all cost changes.
        public static func dStarLite<G, W>(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) -> Self
        where Self == DStarLite<G, W> {
            .init(weight: weight, heuristic: heuristic)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        public static func dStarLite<G: EdgeValuedGraph>(heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> G.Payload)? = nil) -> Self
        where Self == DStarLite<G, Nonnegative<G.Payload>>, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic)
        }
    }

    /// A reverse incremental search. Observers receive vertices whose distances are repaired.
    public struct DStarLite<G: BidirectionalGraph, W: NonnegativeWeight>: IncrementalPathAlgorithm
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = RouteSearchEvent<G.VertexDescriptor>
        let weight: CostDefinition<G, W>
        let heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)?

        /// Configures the original costs of traversable edges.
        public init(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) {
            self.weight = weight
            self.heuristic = heuristic
        }

        /// Shares previously computed suffixes between starts and repairs only inconsistent labels.
        public func planner(
            from start: G.VertexDescriptor,
            to goal: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> DStarLitePlanner<G, W> {
            DStarLitePlanner(start: start, goal: goal, graph: graph, weight: weight, heuristic: heuristic, observation: observation)
        }
    }

    // Every examined cost is a multiple of the smallest bit seen. If the
    // spacing at the largest candidate is no greater than that bit, all
    // partial sums up to that candidate are representable in either order.
    // Include losing edges too: any cheaper path must enter the settled
    // region through one of these candidates. Nonnegative prefixes cannot
    // reduce the cost of the suffix at that boundary.
    private struct ReverseSumPrecision {
        private var smallestBit = Int.max
        private var largestSpacing = Int.min

        mutating func accepts<T: BinaryFloatingPoint>(_ edge: T, total: Any) -> Bool {
            guard let sum = total as? T, sum.isFinite else { return false }
            if edge > 0 {
                smallestBit = min(smallestBit, Int(edge.exponent) - edge.significandWidth)
            }
            largestSpacing = max(largestSpacing, Int(sum.ulp.exponent))
            return largestSpacing <= smallestBit
        }
    }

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

        private struct Rank: Comparable {
            let cost: W.Distance
            let hops: Int
            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.cost == rhs.cost ? lhs.hops < rhs.hops : lhs.cost < rhs.cost
            }
        }

        // The best edge can change while the cost and hop count stay equal.
        private struct Offer {
            let rank: Rank
            let successor: Edge?
        }

        private var start: Vertex
        private let goal: Vertex
        private let graph: G
        // Repairs revisit both directions, and a switch to forward search can
        // occur after reverse repair has already consumed an outgoing row.
        private let retainedRows: MemoizedGraph<G>?
        private let cancellation = GraphCancellation(G.self)
        private let weight: CostDefinition<G, W>
        private let observation: AlgorithmObservation<RouteSearchEvent<Vertex>>?
        private var overrides: [Edge: Cost<W.Distance>] = [:]
        private var changed: Set<Vertex> = []
        private var distances: [Vertex: Rank] = [:]
        private var lookahead: [Vertex: Offer] = [:]
        private var precision = ReverseSumPrecision()
        private let checksPrecision: Bool
        private var needsForwardSearch = false
        private typealias ForwardRoute = (path: Path<Vertex, Edge>, cost: W.Distance)
        // A completed search can have no route. Cancellation leaves no entry.
        private var forwardResult: (source: Vertex, route: ForwardRoute?)?
        private struct Key: Comparable {
            let estimate: Cost<W.Distance>
            let rank: Rank
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.estimate == rhs.estimate ? lhs.rank < rhs.rank : lhs.estimate < rhs.estimate }
        }
        private let heuristic: ((Vertex, Vertex) -> W.Distance)?
        private var queue = HeapFrontier<Vertex, Key>()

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
            retainedRows = G.self is any RepeatableIncidenceRows.Type ? nil : graph.memoized()
            self.weight = weight
            self.observation = observation
            changed.insert(goal)
        }

        /// Changes the origin without discarding already repaired distances.
        /// With a heuristic, recomputes priorities for the remaining frontier.
        public func moveStart(to vertex: Vertex) {
            guard start != vertex else { return }
            start = vertex
            guard heuristic != nil else { return }
            var pending = Set<Vertex>()
            while let entry = queue.pop() { pending.insert(entry.vertex) }
            for v in pending { enqueueIfInconsistent(v, offer: lookahead[v]?.rank) }
        }

        /// Changes one directed edge, or blocks it with nil. Multiple edits are batched until the next query.
        public func setCost(_ cost: W?, for edge: Edge) {
            overrides[edge] = cost.map { .finite($0.distance) } ?? .infinite
            if let source = graph.source(of: edge) { changed.insert(source) }
        }

        /// Discards an override and returns to the original edge cost.
        public func restoreCost(for edge: Edge) {
            overrides[edge] = nil
            if let source = graph.source(of: edge) { changed.insert(source) }
        }

        /// Repairs the search as far as the current start. Nil indicates no representable route or cancellation.
        public func distance() -> W.Distance? {
            guard !cancellation.hasRunOut else { return nil }
            if let retainedRows { return distance(in: retainedRows) }
            return distance(in: graph)
        }

        private func distance<Input: BidirectionalGraph>(in rows: Input) -> W.Distance?
        where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
            if !needsForwardSearch { repair(in: rows) }
            if needsForwardSearch { return forwardRoute(in: rows)?.cost }
            return distances[start]?.cost
        }

        /// Repairs affected costs and follows the best successor at each step.
        public func path() -> Path<Vertex, Edge>? {
            guard distance() != nil else { return nil }
            if needsForwardSearch { return forwardResult?.route?.path }
            guard let hops = distances[start]?.hops else { return nil }
            var vertices = [start]
            var edges: [Edge] = []
            var vertex = start
            while vertex != goal {
                guard edges.count < hops, !cancellation.hasRunOut else { return nil }
                guard let edge = lookahead[vertex]?.successor, let next = graph.destination(of: edge) else { return nil }
                edges.append(edge)
                vertices.append(next)
                vertex = next
            }
            guard !cancellation.hasRunOut else { return nil }
            return Path(source: start, destination: goal, vertices: vertices, edges: edges)
        }

        // Floating-point addition can round differently when edges are summed from
        // the goal. Accumulate in travel order, including for overridden costs.
        private func forwardRoute<Input: IncidenceGraph<Vertex, Edge>>(in rows: Input) -> ForwardRoute? {
            guard !cancellation.hasRunOut else { return nil }
            if changed.isEmpty, let cached = forwardResult, cached.source == start { return cached.route }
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
                    guard !cancellation.hasRunOut, let path = visit.shortestPath(to: goal, in: open) else { return nil }
                    let route = (path, visit.currentDistance())
                    forwardResult = (start, route)
                    return route
                }
            }
            if !cancellation.hasRunOut { forwardResult = (start, nil) }
            return nil
        }

        private func key(_ vertex: Vertex, offer: Rank?) -> Key? {
            guard let rank = inconsistentRank(distances[vertex], offer) else { return nil }
            let estimate = heuristic?(start, vertex) ?? .zero
            precondition(estimate >= .zero)
            return Key(estimate: Cost.finite(rank.cost).addingNonnegative(estimate), rank: rank)
        }

        private func inconsistentRank(_ old: Rank?, _ offer: Rank?) -> Rank? {
            guard old != offer else { return nil }
            if let old, let offer { return min(old, offer) }
            return old ?? offer
        }

        private func update(_ vertex: Vertex, in rows: some IncidenceGraph<Vertex, Edge>) {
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
                        guard let edgeCost = value as? any BinaryFloatingPoint, precision.accepts(edgeCost, total: total) else {
                            needsForwardSearch = true
                            return
                        }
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

        private func enqueueIfInconsistent(_ vertex: Vertex, offer: Rank?) {
            if let priority = key(vertex, offer: offer) { queue.insert(vertex, at: priority) }
        }

        private func repair<Input: BidirectionalGraph>(in rows: Input)
        where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
            for vertex in changed {
                update(vertex, in: rows)
                if needsForwardSearch { return }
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
                    if needsForwardSearch { return }
                }
            }
            if cancellation.hasRunOut {
                distances.removeAll()
                lookahead.removeAll()
                queue = .init()
                changed = [goal]
            }
        }
    }
#endif
