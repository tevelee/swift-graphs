#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// The part of a graph that lies on routes from one vertex to another, in topological order.
    ///
    /// Vertices that the source cannot reach, or that cannot reach the destination, are left out together with any cycle among them.
    @usableFromInline
    struct RouteRegion<Vertex: Hashable, Edge> {
        /// The vertices on routes, or an empty array when the destination is unreachable.
        @usableFromInline let order: [Vertex]
        /// The edges that stay on a route, by source.
        @usableFromInline let outgoing: [Vertex: [(edge: Edge, destination: Vertex)]]

        /// Each vertex is final before its outgoing edges are processed.
        @inlinable func propagate(in graph: some IncidenceGraph<Vertex, Edge>, _ update: (Vertex, Edge, Vertex) -> Void) -> Bool {
            for vertex in order {
                guard !graph.hasRunOut else { return false }
                for (edge, next) in outgoing[vertex, default: []] {
                    guard !graph.hasRunOut else { return false }
                    update(vertex, edge, next)
                }
            }
            return !graph.hasRunOut
        }

        /// Returns `nil` when a cycle lies on a route, so that routes can be arbitrarily long.
        @inlinable
        init?(in graph: some IncidenceGraph<Vertex, Edge>, from source: Vertex, to destination: Vertex) {
            var outgoing = SparsePropertyMap<Vertex, [(edge: Edge, destination: Vertex)]>()
            var incoming: [Vertex: [Vertex]] = [:]
            let reached = reachableVertices(from: source) { vertex, visit in
                guard !graph.hasRunOut else { return }
                var edges: [(edge: Edge, destination: Vertex)] = []
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let next = graph.destination(of: edge) else { continue }
                    edges.append((edge, next))
                    incoming[next, default: []].append(vertex)
                    visit(next)
                }
                outgoing[vertex] = edges
            }

            guard !graph.hasRunOut else { return nil }
            guard reached.contains(destination) else {
                self.order = []
                self.outgoing = [:]
                return
            }

            // Every incoming edge of a vertex in the region is itself on a route.
            var inDegree = DictionaryPropertyMap<Vertex, Int>(defaultValue: 0)
            let region = reachableVertices(from: destination) { vertex, visit in
                guard !graph.hasRunOut else { return }
                let predecessors = incoming[vertex, default: []]
                inDegree[vertex] = predecessors.count
                predecessors.forEach(visit)
            }
            guard inDegree[source] == 0 else { return nil }

            var routes: [Vertex: [(edge: Edge, destination: Vertex)]] = [:]
            routes.reserveCapacity(region.count)
            let order = graph.kahnOrder(startingWith: [source], inDegree: &inDegree) { vertex, visit in
                let edges = (outgoing[vertex] ?? []).filter { region.contains($0.destination) }
                routes[vertex] = edges
                for route in edges { visit(route.destination) }
            }
            guard order.count == region.count else { return nil }
            self.order = order
            self.outgoing = routes
        }
    }
#endif
