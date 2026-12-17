#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension BipartiteGraph where Self: IncidenceGraph & VertexListGraph {
        /// Visit candidates in graph order, keeping the original edge even when it points right to left.
        func forEachMatchingCandidate(
            leftIndex: [VertexDescriptor: Int],
            visit: (VertexDescriptor) -> Void = { _ in },
            candidate: (_ left: Int, _ right: VertexDescriptor, _ edge: EdgeDescriptor, _ reversed: Bool) -> Void
        ) {
            for vertex in vertices() {
                visit(vertex)
                let left = leftIndex[vertex]
                for edge in outgoingEdges(of: vertex) {
                    guard let other = destination(of: edge) else { continue }
                    if let left {
                        guard leftIndex[other] == nil else { continue }
                        candidate(left, other, edge, false)
                    } else if let otherLeft = leftIndex[other] {
                        candidate(otherLeft, vertex, edge, true)
                    }
                }
            }
        }
    }
#endif
