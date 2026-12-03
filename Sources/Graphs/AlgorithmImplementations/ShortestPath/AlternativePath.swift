#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension Path {
        /// Materializes a path from ordered arrivals. A prefix contributes the same number
        /// of edges and arrival vertices, so a spur always retains the root's edge identity.
        @inlinable
        init<Steps: Collection>(
            from source: Vertex,
            following steps: Steps,
            after prefix: (path: Self, edgeCount: Int)? = nil
        ) where Steps.Element == (vertex: Vertex, edge: Edge) {
            let count = (prefix?.edgeCount ?? 0) + steps.count
            var vertices = [Vertex]()
            var edges = [Edge]()
            vertices.reserveCapacity(count + 1)
            edges.reserveCapacity(count)

            vertices.append(source)
            if let (path, edgeCount) = prefix {
                vertices.append(contentsOf: path.vertices.dropFirst().prefix(edgeCount))
                edges.append(contentsOf: path.edges.prefix(edgeCount))
            }
            for (vertex, edge) in steps {
                vertices.append(vertex)
                edges.append(edge)
            }
            self.init(source: source, destination: vertices.last ?? source, vertices: vertices, edges: edges)
        }
    }
#endif
