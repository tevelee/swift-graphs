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
        init?<G: IncidenceGraph<Vertex, Edge>>(in graph: G, from source: Vertex, to destination: Vertex) {
            let cancellation = GraphCancellation(G.self)
            guard !cancellation.hasRunOut else { return nil }
            var outgoing = SparsePropertyMap<Vertex, [(edge: Edge, destination: Vertex)]>()
            var incoming: [Vertex: [Vertex]] = [:]
            let reached = reachableVertices(from: source) { vertex, visit in
                guard !cancellation.hasRunOut else { return }
                var edges: [(edge: Edge, destination: Vertex)] = []
                for edge in graph.outgoingEdges(of: vertex) {
                    guard !cancellation.hasRunOut else { return }
                    guard let next = graph.destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { return }
                    edges.append((edge, next))
                    incoming[next, default: []].append(vertex)
                    guard !cancellation.hasRunOut else { return }
                    visit(next)
                }
                guard !cancellation.hasRunOut else { return }
                outgoing[vertex] = edges
            }

            guard let found = cancellation.checkedRead(reached.contains(destination)) else { return nil }
            guard found else {
                self.order = []
                self.outgoing = [:]
                return
            }

            // Every incoming edge of a vertex in the region is itself on a route.
            var inDegree = DictionaryPropertyMap<Vertex, Int>(defaultValue: 0)
            let region = reachableVertices(from: destination) { vertex, visit in
                guard let predecessors = cancellation.checkedRead(incoming[vertex, default: []]) else { return }
                inDegree[vertex] = predecessors.count
                cancellation.forEach(predecessors, visit)
            }
            guard cancellation.readCount(inDegree[source]) == 0 else { return nil }

            var routes: [Vertex: [(edge: Edge, destination: Vertex)]] = [:]
            routes.reserveCapacity(region.count)
            let order = graph.kahnOrder(startingWith: [source], inDegree: &inDegree) { vertex, visit in
                var edges: [(edge: Edge, destination: Vertex)] = []
                for route in outgoing[vertex] ?? [] {
                    guard let included = cancellation.checkedRead(region.contains(route.destination)) else { return }
                    guard included else { continue }
                    edges.append(route)
                    visit(route.destination)
                }
                guard !cancellation.hasRunOut else { return }
                routes[vertex] = edges
            }
            guard !cancellation.hasRunOut, order.count == region.count else { return nil }
            self.order = order
            self.outgoing = routes
        }
    }
#endif
