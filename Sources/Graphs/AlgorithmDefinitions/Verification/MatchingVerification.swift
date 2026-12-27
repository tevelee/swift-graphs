#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MatchingResult where Edge: Hashable {
        /// Checks the selected edges and proves maximum cardinality by finding an equal-size vertex cover.
        ///
        /// The returned minimum cover explains shortages on either side. Left vertices outside the
        /// cover compete for exactly the right vertices in it, and conversely. Edge direction is ignored.
        /// Each vertex must occur once in the vertex list and once across the two partitions.
        /// This checks cardinality only, even when the matching came from a weighted assignment.
        /// - Complexity: O(V + E) expected time and space.
        @discardableResult
        @inlinable
        public func verify<G: BipartiteGraph & IncidenceGraph & VertexListGraph>(in graph: G) throws -> Set<Vertex>
        where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
            let cancellation = GraphCancellation(G.self)
            return try cancellation.checking { try verifyMatching(in: graph, cancellation: cancellation) }
        }

        @inlinable
        func verifyMatching<G: BipartiteGraph & IncidenceGraph & VertexListGraph>(
            in graph: G,
            cancellation: GraphCancellation
        ) throws -> Set<Vertex> where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
            // An interrupted listing or missing endpoint is not evidence against the certificate.
            let left = try Self.distinctVertices(graph.leftPartition(), cancellation: cancellation)
            let right = try Self.distinctVertices(graph.rightPartition(), cancellation: cancellation)
            let vertices = try Self.distinctVertices(graph.vertices(), cancellation: cancellation)
            guard left == matchedLeftVertices.union(unmatchedLeftVertices),
                right == matchedRightVertices.union(unmatchedRightVertices),
                left.count + right.count == vertices.count, left.union(right) == vertices
            else { throw VerificationError.invalidMatching }

            var missing = Set(matchingEdges)
            guard missing.count == matchingSize else { throw VerificationError.invalidMatching }
            // Each selected pair needs a row for a distinct left vertex.
            var neighbors = [Vertex: [Vertex]](minimumCapacity: matchingSize)
            // The default bipartite list would otherwise scan every edge for every vertex.
            let rows = graph.scannedRows()
            for vertex in vertices {
                try cancellation.check()
                let onLeft = left.contains(vertex)
                func check(_ edge: Edge) throws {
                    try cancellation.check()
                    let destination = graph.destination(of: edge)
                    try cancellation.check()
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
                if let rows {
                    try rows[vertex]?.forEach(check)
                } else {
                    try graph.outgoingEdges(of: vertex).forEach(check)
                }
            }
            try cancellation.check()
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
            try cancellation.check()
            let cover = left.subtracting(reachedLeft).union(reachedRight)
            try cancellation.check()
            guard cover.count == matchingSize else { throw VerificationError.augmentingPath }
            return cover
        }
    }
#endif
