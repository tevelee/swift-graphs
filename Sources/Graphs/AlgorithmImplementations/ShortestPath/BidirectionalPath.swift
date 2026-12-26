#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension GraphPath {
        /// Both searches save the adjacent vertex with the original edge.
        /// Walk toward each root without resolving either endpoint again.
        @inlinable
        init?(
            from source: Vertex,
            to destination: Vertex,
            meetingAt meeting: Vertex,
            cancellation: GraphCancellation,
            forward: (Vertex) -> (vertex: Vertex, edge: Edge)?,
            backward: (Vertex) -> (vertex: Vertex, edge: Edge)?
        ) {
            var vertices = [meeting]
            var edges: [Edge] = []
            var current = meeting
            while !cancellation.hasRunOut, let step = forward(current) {
                edges.append(step.edge)
                vertices.append(step.vertex)
                current = step.vertex
            }
            guard !cancellation.hasRunOut else { return nil }
            vertices.reverse()
            edges.reverse()

            current = meeting
            while !cancellation.hasRunOut, let step = backward(current) {
                edges.append(step.edge)
                vertices.append(step.vertex)
                current = step.vertex
            }
            guard !cancellation.hasRunOut else { return nil }
            self.init(source: source, destination: destination, vertices: vertices, edges: edges)
        }
    }
#endif
