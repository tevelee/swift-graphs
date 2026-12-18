#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MatchingResult where Edge: Hashable {
        /// Checks the selected edges and proves maximum cardinality by finding an equal-size vertex cover.
        ///
        /// The returned minimum cover explains shortages on either side. Left vertices outside the
        /// cover compete for exactly the right vertices in it, and conversely. Edge direction is ignored.
        /// This checks cardinality only, even when the matching came from a weighted assignment.
        /// - Complexity: O(V + E) expected time and space.
        @discardableResult
        public func verify<G: BipartiteGraph & IncidenceGraph & VertexListGraph>(in graph: G) throws -> Set<Vertex>
        where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
            let cancellation = GraphCancellation(G.self)
            func checkCancellation() throws {
                if cancellation.hasRunOut { throw CancellationError() }
            }

            // An interrupted listing or missing endpoint is not evidence against the certificate.
            try checkCancellation()
            let left = Set(graph.leftPartition())
            try checkCancellation()
            let right = Set(graph.rightPartition())
            try checkCancellation()
            let vertices = Set(graph.vertices())
            try checkCancellation()
            guard left == matchedLeftVertices.union(unmatchedLeftVertices),
                right == matchedRightVertices.union(unmatchedRightVertices),
                left.isDisjoint(with: right), left.union(right) == vertices
            else { throw VerificationError.invalidMatching }

            var missing = Set(matchingEdges)
            guard missing.count == matchingSize else { throw VerificationError.invalidMatching }
            var neighbors: [Vertex: [Vertex]] = [:]
            for vertex in vertices {
                try checkCancellation()
                let onLeft = left.contains(vertex)
                for edge in graph.outgoingEdges(of: vertex) {
                    try checkCancellation()
                    let destination = graph.destination(of: edge)
                    try checkCancellation()
                    guard let next = destination, (onLeft ? right : left).contains(next) else {
                        throw VerificationError.invalidPartition
                    }
                    let (a, b) = onLeft ? (vertex, next) : (next, vertex)
                    neighbors[a, default: []].append(b)
                    if missing.remove(edge) != nil {
                        guard let index = matching.positions[a], matchingEdges[index] == edge, partner(of: a) == b else {
                            throw VerificationError.invalidMatching
                        }
                    }
                }
            }
            try checkCancellation()
            guard missing.isEmpty else { throw VerificationError.invalidMatching }

            // Collapse two alternating steps into a single hop between left vertices.
            var reachedRight: Set<Vertex> = []
            let reachedLeft = Graphs.reachableVertices(fromAnyOf: unmatchedLeftVertices) { a, visit in
                for b in neighbors[a, default: []] {
                    guard !cancellation.hasRunOut else { return }
                    guard reachedRight.insert(b).inserted else { continue }
                    if let mate = partner(of: b) { visit(mate) }
                }
            }
            try checkCancellation()
            let cover = left.subtracting(reachedLeft).union(reachedRight)
            guard cover.count == matchingSize else { throw VerificationError.augmentingPath }
            return cover
        }
    }
#endif
