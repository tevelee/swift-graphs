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
            let left = Set(graph.leftPartition())
            let right = Set(graph.rightPartition())
            let vertices = Set(graph.vertices())
            guard left == matchedLeftVertices.union(unmatchedLeftVertices),
                right == matchedRightVertices.union(unmatchedRightVertices),
                left.isDisjoint(with: right), left.union(right) == vertices
            else { throw VerificationError.invalidMatching }

            var missing = Set(matchingEdges)
            guard missing.count == matchingSize else { throw VerificationError.invalidMatching }
            var neighbors: [Vertex: [Vertex]] = [:]
            let cancellation = GraphCancellation(G.self)
            for vertex in vertices {
                if cancellation.hasRunOut { throw CancellationError() }
                let onLeft = left.contains(vertex)
                for edge in graph.outgoingEdges(of: vertex) {
                    if cancellation.hasRunOut { throw CancellationError() }
                    guard let next = graph.destination(of: edge), (onLeft ? right : left).contains(next) else {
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
            if graph.hasRunOut { throw CancellationError() }
            guard missing.isEmpty else { throw VerificationError.invalidMatching }

            // Collapse two alternating steps into a single hop between left vertices.
            var reachedRight: Set<Vertex> = []
            let reachedLeft = Graphs.reachableVertices(fromAnyOf: unmatchedLeftVertices) { a, visit in
                for b in neighbors[a, default: []] where reachedRight.insert(b).inserted {
                    if let mate = partner(of: b) { visit(mate) }
                }
            }
            let cover = left.subtracting(reachedLeft).union(reachedRight)
            guard cover.count == matchingSize else { throw VerificationError.augmentingPath }
            return cover
        }
    }
#endif
