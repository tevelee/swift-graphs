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
            let firstIncidence = unusedUndirectedEdgeFilter()
            var closingEdge: EdgeDescriptor?
            let tracking = AlgorithmObservation<DepthFirstSearch<Self>.Event> { event in
                switch event {
                    case .treeEdgeTraversed(let edge):
                        _ = firstIncidence?(edge)
                    case .backEdgeTraversed(let edge):
                        guard firstIncidence?(edge) != false, closingEdge == nil else { return }
                        closingEdge = edge
                    default:
                        break
                }
            }

            var forest = DepthFirstSearch<Self>.Forest(graph: self, observation: tracking)
            // The vertices being explored, each with the edge that reached it.
            var active: [(vertex: VertexDescriptor, edge: EdgeDescriptor?)] = []
            for root in vertices() where forest.startTree(at: root) {
                while let step = forest.advance(allowing: { _, _, _ in true }) {
                    if let closingEdge, let target = destination(of: closingEdge),
                        let start = active.lastIndex(where: { $0.vertex == target })
                    {
                        return Path(
                            source: target,
                            destination: target,
                            vertices: active[start...].map(\.vertex) + [target],
                            edges: active[(start + 1)...].compactMap(\.edge) + [closingEdge]
                        )
                    }
                    switch step {
                        case .discovered(let vertex, let edge, _): active.append((vertex, edge))
                        case .finished: active.removeLast()
                    }
                }
            }
            return nil
        }
    }
#endif
