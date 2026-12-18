#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds one cycle by following outgoing edges.
        ///
        /// Use it to explain why a graph cannot be sorted. The path starts and ends at the same vertex and
        /// visits every other vertex once. A loop is a cycle of one edge. On an undirected view, going back
        /// along the same edge is not a cycle.
        ///
        /// ```swift
        /// if let cycle = modules.findCycle() {
        ///     print(cycle.vertices.joined(separator: " → "))  // App → Feed → App
        /// }
        /// ```
        ///
        /// For a lazy graph, search a `snapshot(reachableFrom:)` of the part you are interested in.
        ///
        /// - Returns: The first cycle found by depth-first search, or `nil` when the graph is acyclic.
        /// - Complexity: O(V + E).
        @inlinable
        public func findCycle() -> Path<VertexDescriptor, EdgeDescriptor>? {
            guard !hasRunOut else { return nil }
            var active: [(vertex: VertexDescriptor, edge: EdgeDescriptor?)] = []
            let closing = firstCycleEdge(roots: vertices()) { step in
                switch step {
                    case .discovered(let vertex, let edge, _): active.append((vertex, edge))
                    case .finished: active.removeLast()
                }
            }
            guard let closing, let start = active.lastIndex(where: { $0.vertex == closing.target }) else { return nil }
            return Path(
                source: closing.target,
                destination: closing.target,
                vertices: active[start...].map(\.vertex) + [closing.target],
                edges: active[(start + 1)...].compactMap(\.edge) + [closing.edge]
            )
        }
    }
#endif
