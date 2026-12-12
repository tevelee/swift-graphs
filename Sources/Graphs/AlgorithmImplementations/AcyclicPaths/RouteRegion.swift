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

        /// Returns `nil` when a cycle lies on a route, so that routes can be arbitrarily long.
        @inlinable
        init?(in graph: some IncidenceGraph<Vertex, Edge>, from source: Vertex, to destination: Vertex) {
            var outgoing: [Vertex: [(edge: Edge, destination: Vertex)]] = [source: []]
            var incoming: [Vertex: [Vertex]] = [:]
            var pending = [source]
            while let vertex = pending.popLast() {
                guard !graph.hasRunOut else { return nil }
                var edges: [(edge: Edge, destination: Vertex)] = []
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let next = graph.destination(of: edge) else { continue }
                    edges.append((edge, next))
                    incoming[next, default: []].append(vertex)
                    if outgoing[next] == nil {
                        outgoing[next] = []
                        pending.append(next)
                    }
                }
                outgoing[vertex] = edges
            }

            guard outgoing[destination] != nil else {
                self.order = []
                self.outgoing = [:]
                return
            }

            let region = reachableVertices(from: destination) { vertex, visit in
                guard !graph.hasRunOut else { return }
                incoming[vertex]?.forEach(visit)
            }

            // Every other vertex of the region has an incoming edge within it, so the source must come first.
            var unprocessed: [Vertex: Int] = [:]
            var routes: [Vertex: [(edge: Edge, destination: Vertex)]] = [:]
            for vertex in region {
                guard !graph.hasRunOut else { return nil }
                unprocessed[vertex] = incoming[vertex]?.count ?? 0
                routes[vertex] = outgoing[vertex, default: []].filter { region.contains($0.destination) }
            }
            guard unprocessed[source, default: 0] == 0 else { return nil }
            var order = [source]
            var next = 0
            while next < order.count {
                guard !graph.hasRunOut else { return nil }
                for (_, destination) in routes[order[next], default: []] {
                    unprocessed[destination, default: 0] -= 1
                    if unprocessed[destination] == 0 { order.append(destination) }
                }
                next += 1
            }
            guard order.count == region.count else { return nil }
            self.order = order
            self.outgoing = routes
        }
    }
#endif
