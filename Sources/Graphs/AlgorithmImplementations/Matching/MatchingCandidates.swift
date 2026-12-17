#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension BipartiteGraph where Self: IncidenceGraph & VertexListGraph {
        /// Visit candidates in graph order, keeping the original edge even when it points right to left.
        @inline(__always)
        func forEachMatchingCandidate(
            leftIndex: [VertexDescriptor: Int],
            visit: (VertexDescriptor) -> Void = { _ in },
            candidate: (_ left: Int, _ right: VertexDescriptor, _ edge: EdgeDescriptor, _ reversed: Bool) -> Void
        ) {
            let cancellation = GraphCancellation(Self.self)
            for vertex in vertices() {
                guard !cancellation.hasRunOut else { return }
                visit(vertex)
                guard !cancellation.hasRunOut else { return }
                let left = leftIndex[vertex]
                for edge in outgoingEdges(of: vertex) {
                    guard let other = destination(of: edge) else { continue }
                    guard !cancellation.hasRunOut else { return }
                    if let left {
                        candidate(left, other, edge, false)
                    } else if let otherLeft = leftIndex[other] {
                        candidate(otherLeft, vertex, edge, true)
                    }
                }
            }
        }
    }
#endif
