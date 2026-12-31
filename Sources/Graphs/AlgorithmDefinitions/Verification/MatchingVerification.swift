extension MatchingResult where Edge: Equatable {
    /// Checks the selected edges and proves maximum cardinality by finding an equal-size vertex cover.
    ///
    /// The returned minimum cover explains shortages on either side. Left vertices outside the
    /// cover compete for exactly the right vertices in it, and conversely. Edge direction is ignored.
    /// Each vertex must occur once across the two partitions. If the graph also supplies
    /// a vertex list, it must contain those same vertices exactly once.
    /// This checks cardinality only, even when the matching came from a weighted assignment.
    /// If every left vertex is matched, the left partition itself is a minimum cover.
    /// The verifier still checks every offer, including the identity of parallel edges.
    /// - Complexity: O(V + E) expected time with linear incidence traversal. Unindexed COO
    ///   storage scans all allocated slots. The verifier uses O(V) extra space when every
    ///   left vertex is matched and O(V + E) otherwise, excluding graph-provided sequences.
    @discardableResult
    @inlinable
    public func verify<G: BipartiteGraph & IncidenceGraph>(in graph: G) throws -> Set<Vertex>
    where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        let cancellation = GraphCancellation(G.self)
        return try cancellation.checking { try verifyMatching(in: graph, cancellation: cancellation) }
    }

    @inlinable
    func verifyMatching<G: BipartiteGraph & IncidenceGraph>(
        in graph: G,
        cancellation: GraphCancellation
    ) throws -> Set<Vertex> where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        // An interrupted listing or missing endpoint is not evidence against the certificate.
        let left = try Self.distinctVertices(graph.leftPartition(), cancellation: cancellation)
        let right = try Self.distinctVertices(graph.rightPartition(), cancellation: cancellation)
        if let listed = graph as? any BipartiteGraph & VertexListGraph {
            // Recover the independent listing even through a less constrained generic caller.
            func check<L: BipartiteGraph & VertexListGraph>(_ source: L) throws {
                let listing = try MatchingResult<L.VertexDescriptor, Edge>.distinctVertices(source.vertices(), cancellation: cancellation)
                guard listing.count == left.count + right.count, let vertices = listing as? Set<Vertex>, vertices == left.union(right)
                else { throw VerificationError.invalidMatching }
            }
            try check(listed)
        } else if !left.isDisjoint(with: right) {
            throw VerificationError.invalidMatching
        }
        guard left == matchedLeftVertices.union(unmatchedLeftVertices), right == matchedRightVertices.union(unmatchedRightVertices)
        else { throw VerificationError.invalidMatching }

        // Each endpoint indexes one pair. Compare only the edge selected for that pair.
        var found = Array(repeating: false, count: matchingSize)
        let coversLeft = unmatchedLeftVertices.isEmpty
        var neighbors = [Vertex: [Vertex]](minimumCapacity: coversLeft ? 0 : matchingSize)
        func check(_ edge: Edge, from vertex: Vertex, to next: Vertex, onLeft: Bool) throws {
            guard (onLeft ? right : left).contains(next) else { throw VerificationError.invalidPartition }
            try cancellation.check()
            let (a, b) = onLeft ? (vertex, next) : (next, vertex)
            if !coversLeft {
                neighbors[a, default: []].append(b)
                try cancellation.check()
            }
            // Either endpoint lookup can cancel inside a caller's hash or equality check.
            guard let index = matching.positions[a], !found[index] else { return }
            try cancellation.check()
            guard matching.positions[b] == index else { return }
            try cancellation.check()
            if matchingEdges[index] == edge { found[index] = true }
        }

        if let scan = graph.storedEdgeScan {
            // A row query on these stores would scan every edge for each vertex.
            try scan { edge, source, destination in
                try cancellation.check()
                let onLeft = left.contains(source)
                try cancellation.check()
                guard onLeft || right.contains(source) else { throw VerificationError.invalidPartition }
                try cancellation.check()
                try check(edge, from: source, to: destination, onLeft: onLeft)
            }
        } else {
            // The original partition sequences may be single-pass.
            for vertex in JoinedSequences(left, right) {
                try cancellation.check()
                let onLeft = left.contains(vertex)
                try cancellation.check()
                for edge in graph.outgoingEdges(of: vertex) {
                    try cancellation.check()
                    let destination = graph.destination(of: edge)
                    try cancellation.check()
                    guard let next = destination else { throw VerificationError.invalidPartition }
                    try check(edge, from: vertex, to: next, onLeft: onLeft)
                }
            }
        }
        try cancellation.check()
        guard !found.contains(false) else { throw VerificationError.invalidMatching }
        if coversLeft { return left }

        // Collapse two alternating steps into a single hop between left vertices.
        // A free right endpoint completes an augmenting path immediately.
        var cover: Set<Vertex> = []
        let reachedLeft = try Graphs.reachableVertices(startingWith: unmatchedLeftVertices) { a, visit in
            try cancellation.check()
            for b in neighbors[a, default: []] {
                try cancellation.check()
                guard cover.insert(b).inserted else { continue }
                try cancellation.check()
                guard let mate = partner(of: b) else { throw VerificationError.augmentingPath }
                try cancellation.check()
                visit(mate)
            }
        }

        // All unmatched left vertices were seeds. Only unreached matched ones can complete the cover.
        for a in matchedLeftVertices {
            try cancellation.check()
            guard !reachedLeft.contains(a) else { continue }
            try cancellation.check()
            cover.insert(a)
        }
        try cancellation.check()
        guard cover.count == matchingSize else { throw VerificationError.augmentingPath }
        return cover
    }
}
