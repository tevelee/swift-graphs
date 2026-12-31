extension BipartiteGraph where Self: IncidenceGraph & VertexListGraph {
    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        /// Visit candidates in graph order, keeping the original edge even when it points right to left.
        @inline(__always)
        @inlinable
        func forEachMatchingCandidate(
            leftIndex: [VertexDescriptor: Int],
            visit: (VertexDescriptor) -> Void = { _ in },
            candidate: (_ left: Int, _ right: VertexDescriptor, _ edge: EdgeDescriptor, _ reversed: Bool) -> Void
        ) {
            let cancellation = GraphCancellation(Self.self)
            let rows = scannedRows()
            for vertex in vertices() {
                guard !cancellation.hasRunOut else { return }
                visit(vertex)
                guard !cancellation.hasRunOut else { return }
                let left = leftIndex[vertex]
                func read(_ edges: some Sequence<EdgeDescriptor>) {
                    for edge in edges {
                        guard let other = destination(of: edge) else { continue }
                        guard !cancellation.hasRunOut else { return }
                        if let left {
                            candidate(left, other, edge, false)
                        } else if let otherLeft = leftIndex[other] {
                            candidate(otherLeft, vertex, edge, true)
                        }
                    }
                }
                if let rows {
                    if let row = rows[vertex] { read(row) }
                } else {
                    read(outgoingEdges(of: vertex))
                }
            }
        }
    #endif
}

extension BipartiteGraph where Self: IncidenceGraph {
    /// A bipartite list keeps its edges without rows by default. Asking for each row would read all edges once per vertex.
    @inlinable
    func scannedRows() -> [VertexDescriptor: [EdgeDescriptor]]? {
        func grouped<G: ScannedIncidences>(_ graph: G) -> [VertexDescriptor: [EdgeDescriptor]]? {
            graph.groupedOutgoingEdges() as? [VertexDescriptor: [EdgeDescriptor]]
        }
        guard let graph = self as? any ScannedIncidences else { return nil }
        return grouped(graph)
    }
}
