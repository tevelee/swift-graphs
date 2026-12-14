#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncrementalPathAlgorithm {
        /// D* Lite estimates cost from the moving start to each vertex. Supply a nonnegative,
        /// consistent lower bound, zero at identity, valid after all cost changes.
        public static func dStarLite<G, W>(weight: CostDefinition<G, W>, heuristic: ((G.VertexDescriptor, G.VertexDescriptor) -> W.Distance)? = nil) -> Self
        where Self == DStarLite<G, W> {
            .init(weight: weight, heuristic: heuristic)
        }
    }

    /// A reverse incremental search. Observers receive vertices whose distances are repaired.
    public struct DStarLite<G: BidirectionalGraph, W: NonnegativeWeight>: IncrementalPathAlgorithm
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
        public typealias Graph = G
        public typealias Event = G.VertexDescriptor
        let weight: CostDefinition<G, W>
        let heuristic: ((Event, Event) -> W.Distance)?

        /// Configures the original costs of traversable edges.
        public init(weight: CostDefinition<G, W>, heuristic: ((Event, Event) -> W.Distance)? = nil) {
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

    /// A single mutable planning session. Keep topology and base costs stable, use one
    /// execution context and do not call the planner from its observation callbacks.
    /// Hop counts break ties so
    /// even a zero-cost cycle cannot support an obsolete distance after a closure.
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

        private var start: Vertex
        private let goal: Vertex
        private let graph: G
        private let weight: CostDefinition<G, W>
        private let observation: AlgorithmObservation<Vertex>?
        private var overrides: [Edge: Cost<W.Distance>] = [:]
        private var changed: Set<Vertex> = []
        private var distances: [Vertex: Rank] = [:]
        private var lookahead: [Vertex: Rank] = [:]
        private var successor: [Vertex: Edge] = [:]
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
            observation: AlgorithmObservation<Vertex>?
        ) {
            self.heuristic = heuristic
            self.start = start
            self.goal = goal
            self.graph = graph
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
            for v in pending {
                if let priority = key(v) { queue.insert(v, at: priority) }
            }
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
            repair()
            return distances[start]?.cost
        }

        /// Repairs affected costs and follows the best successor at each step.
        public func path() -> Path<Vertex, Edge>? {
            guard distance() != nil else { return nil }
            var vertices = [start]
            var edges = [Edge]()
            var vertex = start
            while vertex != goal {
                guard !graph.hasRunOut, let edge = successor[vertex], let next = graph.destination(of: edge) else { return nil }
                edges.append(edge)
                vertices.append(next)
                vertex = next
            }
            return Path(source: start, destination: goal, vertices: vertices, edges: edges)
        }

        private func key(_ vertex: Vertex) -> Key? {
            guard let rank = inconsistentRank(vertex) else { return nil }
            let estimate = heuristic?(start, vertex) ?? .zero
            precondition(estimate >= .zero)
            return Key(estimate: Cost.finite(rank.cost).addingNonnegative(estimate), rank: rank)
        }
        private func inconsistentRank(_ vertex: Vertex) -> Rank? {
            let old = distances[vertex]
            let offer = lookahead[vertex]
            guard old != offer else { return nil }
            if let old, let offer { return min(old, offer) }
            return old ?? offer
        }

        private func update(_ vertex: Vertex) {
            if vertex == goal {
                lookahead[vertex] = Rank(cost: .zero, hops: 0)
            } else {
                var best = Cost<Rank>.infinite
                var bestEdge: Edge?
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let next = graph.destination(of: edge), let suffix = distances[next] else { continue }
                    let cost = overrides[edge] ?? .finite(weight.costToExplore(edge, graph).distance)
                    guard case .finite(let total) = cost.addingNonnegative(suffix.cost) else { continue }
                    let candidate = Rank(cost: total, hops: suffix.hops + 1)
                    if .finite(candidate) < best {
                        best = .finite(candidate)
                        bestEdge = edge
                    }
                }
                if case .finite(let rank) = best { lookahead[vertex] = rank } else { lookahead[vertex] = nil }
                successor[vertex] = bestEdge
            }
            if let priority = key(vertex) { queue.insert(vertex, at: priority) }
        }

        private func repair() {
            for vertex in changed { update(vertex) }
            changed.removeAll()
            while !graph.hasRunOut, let (vertex, priority) = queue.pop() {
                guard key(vertex) == priority else { continue }
                if key(start) == nil, let bound = distances[start], Key(estimate: .finite(bound.cost), rank: bound) <= priority {
                    queue.insert(vertex, at: priority)
                    break
                }
                observation?.receive(vertex)
                if let offer = lookahead[vertex], offer == priority.rank {
                    distances[vertex] = offer
                } else {
                    // Invalidate a too-cheap label before propagating the change backwards.
                    distances[vertex] = nil
                    update(vertex)
                }
                for edge in graph.incomingEdges(of: vertex) {
                    if let previous = graph.source(of: edge) { update(previous) }
                }
            }
            if graph.hasRunOut {
                distances.removeAll()
                lookahead.removeAll()
                successor.removeAll()
                queue = .init()
                changed = [goal]
            }
        }
    }
#endif
