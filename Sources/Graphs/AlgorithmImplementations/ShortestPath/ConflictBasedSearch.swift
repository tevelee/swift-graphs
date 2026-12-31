#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    extension MultiAgentPathAlgorithm {
        /// Minimizes the sum of final arrival times among schedules of at most
        /// maximumSteps moves per agent. A wait counts as one move.
        @inlinable
        public static func conflictBasedSearch<G>(maximumSteps: Int) -> Self where Self == ConflictBasedSearch<G> {
            precondition(maximumSteps >= 0)
            return .init(limit: maximumSteps)
        }
    }

    /// Conflict-based search on a finite graph. Agents cannot share a vertex or swap
    /// positions in a single step. Each observation identifies an agent being replanned.
    /// When a graph cannot promise repeatable outgoing edges, the search retains
    /// the rows it visits for the duration of this query, using up to O(V + E) extra space.
    /// The constraint tree can grow exponentially with the number of conflicts.
    public struct ConflictBasedSearch<G: IncidenceGraph>: MultiAgentPathAlgorithm where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        /// Progress of the conflict-based search.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The index of the agent whose route is being planned.
            case planning(agent: Int)
        }

        /// Selectors for agent planning events.
        public enum EventCases {
            /// Selects the index of the agent being planned.
            public static var planning: AlgorithmEventCase<Event, Int> {
                .init { event in
                    switch event {
                        case .planning(let agent): return agent
                    }
                }
            }
        }

        /// The vertices that agents move between.
        public typealias Vertex = G.VertexDescriptor
        @usableFromInline let limit: Int
        @usableFromInline let cancellation = GraphCancellation(G.self)
        @usableFromInline var rule: ((Int, Vertex, Vertex, Int) -> Bool)?
        @inlinable
        init(limit: Int) { self.limit = limit }

        /// Checks agent index, origin, destination and arrival tick for moves and waits.
        /// The start is checked as a wait at tick zero. Goal waits must be legal through maximumSteps.
        /// Supply a stable rule. Repeated rules all have to pass.
        @inlinable
        public func allowingMove(_ permits: @escaping (Int, Vertex, Vertex, Int) -> Bool) -> Self {
            var copy = self
            if let rule {
                copy.rule = { [cancellation] agent, from, to, time in
                    rule(agent, from, to, time) && !cancellation.hasRunOut && permits(agent, from, to, time)
                }
            } else {
                copy.rule = permits
            }
            return copy
        }
        @usableFromInline
        struct State: Hashable {
            @usableFromInline let vertex: Vertex
            @usableFromInline let time: Int

            @inlinable
            init(vertex: Vertex, time: Int) {
                self.vertex = vertex
                self.time = time
            }
        }
        @usableFromInline
        enum Ban: Hashable {
            case occupy(State)
            case move(Vertex, State)
        }
        @usableFromInline
        struct Plan {
            @usableFromInline var routes: [[Vertex]]
            @usableFromInline var bans: [Set<Ban>]

            @inlinable
            init(routes: [[Vertex]], bans: [Set<Ban>]) {
                self.routes = routes
                self.bans = bans
            }
            @inlinable
            var cost: Int { routes.reduce(0) { $0 + $1.count - 1 } }
        }

        @inlinable
        func route(
            _ trip: (from: Vertex, to: Vertex),
            agent: Int,
            in graph: G,
            rows: SearchRows<G>?,
            bans: Set<Ban>
        ) -> [Vertex]? {
            guard !cancellation.hasRunOut else { return nil }
            // Without time restrictions, waiting or revisiting a vertex cannot improve arrival.
            if rule == nil && bans.isEmpty {
                var visits = BreadthFirstSearchVisits(on: graph, from: trip.from)
                visits.rows = rows
                var search = visits.makeIterator()
                return search.path(to: trip.to, withinHops: limit)?.vertices
            }
            let start = State(vertex: trip.from, time: 0)
            guard rule?(agent, trip.from, trip.from, 0) != false, !cancellation.hasRunOut, !bans.contains(.occupy(start)) else { return nil }
            // A goal can be visited earlier, but staying there is only legal after its last ban.
            var lastBan = -1
            for case .occupy(let state) in bans where state.vertex == trip.to { lastBan = max(lastBan, state.time) }
            // The final arrival may coincide with the last prohibited wait.
            if let rule {
                var tick = limit
                while tick > 0 && tick - 1 > lastBan {
                    guard !cancellation.hasRunOut else { return nil }
                    if !rule(agent, trip.to, trip.to, tick) {
                        lastBan = tick - 1
                        break
                    }
                    tick -= 1
                }
            }
            let network = LazyIncidenceGraph<State, SimpleEdge<State>, [SimpleEdge<State>]> { state in
                guard state.time < limit, !cancellation.hasRunOut else { return [] }
                var edges: [SimpleEdge<State>] = []
                func offer(_ v: Vertex) {
                    guard !cancellation.hasRunOut else { return }
                    let next = State(vertex: v, time: state.time + 1)
                    if rule?(agent, state.vertex, v, next.time) != false, !cancellation.hasRunOut,
                        !bans.contains(.occupy(next)), !bans.contains(.move(state.vertex, next))
                    {
                        edges.append(.init(source: state, destination: next))
                    }
                }
                func expand(_ outgoing: some Sequence<G.EdgeDescriptor>) {
                    for edge in outgoing {
                        guard !cancellation.hasRunOut else { return }
                        if let v = graph.destination(of: edge), v != state.vertex { offer(v) }
                    }
                }
                if let rows {
                    expand(rows.edges(of: state.vertex, in: graph, cancellation: cancellation))
                } else {
                    expand(graph.outgoingEdges(of: state.vertex))
                }
                offer(state.vertex)
                return cancellation.hasRunOut ? [] : edges
            }
            return network.shortestPath(from: start, until: { $0.vertex == trip.to && $0.time > lastBan }, using: .bfs())?.vertices.map(\.vertex)
        }

        @inlinable
        func conflict(in routes: [[Vertex]]) -> [(agent: Int, ban: Ban)]? {
            func position(_ agent: Int, _ time: Int) -> Vertex {
                let path = routes[agent]
                return path[min(time, path.count - 1)]
            }
            for time in 0 ..< (routes.lazy.map(\.count).max() ?? 0) {
                var occupants: [Vertex: Int] = [:]
                for agent in routes.indices {
                    guard !cancellation.hasRunOut else { return nil }
                    let v = position(agent, time)
                    if let other = occupants.updateValue(agent, forKey: v) {
                        let ban = Ban.occupy(State(vertex: v, time: time))
                        return [(agent, ban), (other, ban)]
                    }
                }
                guard time > 0 else { continue }
                for agent in routes.indices {
                    guard !cancellation.hasRunOut else { return nil }
                    let a = position(agent, time - 1)
                    let b = position(agent, time)
                    if a != b, !cancellation.hasRunOut, let other = occupants[a], !cancellation.hasRunOut, position(other, time - 1) == b {
                        return [(agent, .move(a, State(vertex: b, time: time))), (other, .move(b, State(vertex: a, time: time)))]
                    }
                }
            }
            return nil
        }

        /// Splits each conflict into two restrictions, repairing only the affected agent via BFS.
        @inlinable
        public func agentSchedules(for trips: [(from: Vertex, to: Vertex)], in graph: G, observation: AlgorithmObservation<Event>?) -> [[Vertex]]? {
            func distinct(_ endpoint: ((from: Vertex, to: Vertex)) -> Vertex) -> Bool {
                var seen: Set<Vertex> = []
                for trip in trips {
                    guard !cancellation.hasRunOut, seen.insert(endpoint(trip)).inserted else { return false }
                }
                return !cancellation.hasRunOut
            }
            guard distinct({ $0.from }), distinct({ $0.to }) else { return nil }
            // Ticks, agents and repaired plans share edges, but each checks its own moves.
            let rows = SearchRows<G>.forReopening()
            var root = Plan(routes: [], bans: Array(repeating: [], count: trips.count))
            for agent in trips.indices {
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.planning(agent: agent))
                guard let path = route(trips[agent], agent: agent, in: graph, rows: rows, bans: []) else { return nil }
                root.routes.append(path)
            }
            var queue = HeapFrontier<Plan, Int>()
            queue.insert(root, at: root.cost)
            var visited = Set([root.bans])
            while !cancellation.hasRunOut, let (plan, _) = queue.pop() {
                guard let conflict = conflict(in: plan.routes) else { return cancellation.hasRunOut ? nil : plan.routes }
                for (agent, ban) in conflict {
                    guard !cancellation.hasRunOut else { return nil }
                    var child = plan
                    child.bans[agent].insert(ban)
                    guard !cancellation.hasRunOut else { return nil }
                    guard visited.insert(child.bans).inserted else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    observation?.receive(.planning(agent: agent))
                    guard let path = route(trips[agent], agent: agent, in: graph, rows: rows, bans: child.bans[agent]) else { continue }
                    child.routes[agent] = path
                    queue.insert(child, at: child.cost)
                }
            }
            return nil
        }
    }

    extension ConflictBasedSearch.Event: Sendable {}
#endif
