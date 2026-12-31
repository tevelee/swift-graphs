#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    // A vertex listing can be a join of the same single-pass partitions.
    // Keep both sides for candidate rows, partner writes and unmatched vertices.
    @usableFromInline
    struct MatchingPartitions<Vertex: Hashable> {
        @usableFromInline let left: [Vertex]
        @usableFromInline let right: [Vertex]
        @usableFromInline let leftIndex: [Vertex: Int]
        @usableFromInline let cancellation: GraphCancellation

        @inlinable
        init<G: BipartiteGraph>(_ graph: G) where G.VertexDescriptor == Vertex {
            let cancellation = GraphCancellation(G.self)
            self.cancellation = cancellation
            left = cancellation.collected(graph.leftPartition())
            leftIndex =
                cancellation.enabled
                ? VertexOrdering(orderedVertices: left, cancellation: cancellation).vertexPositions
                : VertexOrdering(orderedVertices: left).vertexPositions
            right = cancellation.collected(graph.rightPartition())
        }
    }

    extension BipartiteGraph where Self: IncidenceGraph {
        /// Visit candidates in partition order, keeping the original edge even when it points right to left.
        @inline(__always)
        @inlinable
        func forEachMatchingCandidate(
            in partitions: MatchingPartitions<VertexDescriptor>,
            visit: (VertexDescriptor) -> Void = { _ in },
            candidate: (_ left: Int, _ right: VertexDescriptor, _ edge: EdgeDescriptor, _ reversed: Bool) -> Void
        ) {
            let cancellation = partitions.cancellation
            let leftIndex = partitions.leftIndex
            guard !cancellation.hasRunOut else { return }
            let rows = scannedRows()

            func scan(_ vertex: VertexDescriptor, left: Int?) {
                visit(vertex)
                guard !cancellation.hasRunOut else { return }
                func read(_ edges: some Sequence<EdgeDescriptor>) {
                    for edge in edges {
                        guard !cancellation.hasRunOut else { return }
                        guard let other = destination(of: edge) else { continue }
                        guard !cancellation.hasRunOut else { return }
                        if let left {
                            candidate(left, other, edge, false)
                        } else if let otherLeft = leftIndex[other], !cancellation.hasRunOut {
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

            // Only a right-to-left edge needs to look up its left endpoint.
            for (index, vertex) in partitions.left.enumerated() {
                guard !cancellation.hasRunOut else { return }
                scan(vertex, left: index)
            }
            for vertex in partitions.right {
                guard !cancellation.hasRunOut else { return }
                scan(vertex, left: nil)
            }
        }
    }
#endif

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
