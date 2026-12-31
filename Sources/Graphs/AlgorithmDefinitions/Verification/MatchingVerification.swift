extension MatchingResult where Edge: Equatable {
    /// Checks the selected edges and proves maximum cardinality by finding an equal-size vertex cover.
    ///
    /// If a vertex appears on both sides, the verifier throws
    /// ``VerificationError/invalidPartition`` at its first appearance on the right.
    ///
    /// The returned minimum cover explains shortages on either side. Left vertices outside the
    /// cover compete for exactly the right vertices in it, and conversely. Edge direction is ignored.
    /// Each vertex must occur once across the two partitions. If the graph also supplies
    /// a vertex list, it must contain those same vertices exactly once.
    /// This checks cardinality only, even when the matching came from a weighted assignment.
    /// If every left vertex is matched, the left partition itself is a minimum cover.
    /// The verifier still checks every offer, including the identity of parallel edges.
    /// An offer with a missing source or in the wrong outgoing row throws
    /// ``VerificationError/invalidPartition`` before the destination lookup.
    /// - Complexity: O(V + E) expected time with linear incidence traversal. Unindexed COO
    ///   storage scans all allocated slots. The verifier uses O(V) extra space when every
    ///   left vertex is matched and O(V + P) otherwise, excluding graph-provided sequences.
    ///   P counts distinct pairs of adjacent vertices, regardless of parallel edges or direction.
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
        func contains(_ vertex: Vertex, in set: Set<Vertex>) throws -> Bool {
            let present = set.contains(vertex)
            try cancellation.check()
            return present
        }

        // An interrupted listing or missing endpoint is not evidence against the certificate.
        let left = try Self.distinctVertices(graph.leftPartition(), cancellation: cancellation)
        let right = try Self.distinctVertices(graph.rightPartition(), excluding: left, cancellation: cancellation)

        func checkSides(_ vertices: some Sequence<Vertex>) throws {
            guard left.count == matchedLeftVertices.count + unmatchedLeftVertices.count,
                right.count == matchedRightVertices.count + unmatchedRightVertices.count
            else { throw VerificationError.invalidMatching }
            for vertex in vertices {
                let onLeft = try contains(vertex, in: left)
                guard try onLeft != contains(vertex, in: right) else { throw VerificationError.invalidMatching }
                let matched = onLeft ? matchedLeftVertices : matchedRightVertices
                let unmatched = onLeft ? unmatchedLeftVertices : unmatchedRightVertices
                guard try contains(vertex, in: matched) || contains(vertex, in: unmatched) else {
                    throw VerificationError.invalidMatching
                }
            }
        }
        if let listed = graph as? any BipartiteGraph & VertexListGraph {
            // Recover the independent listing even through a less constrained generic caller.
            func check<L: BipartiteGraph & VertexListGraph>(_ source: L) throws {
                let listing = try MatchingResult<L.VertexDescriptor, Edge>.distinctVertices(source.vertices(), cancellation: cancellation)
                guard listing.count == left.count + right.count, let vertices = listing as? Set<Vertex>
                else { throw VerificationError.invalidMatching }
                try checkSides(vertices)
            }
            try check(listed)
        } else {
            try checkSides(JoinedSequences(left, right))
        }

        // Each endpoint indexes one pair. Compare only the edge selected for that pair.
        var found = Array(repeating: false, count: matchingSize)
        let coversLeft = unmatchedLeftVertices.isEmpty
        // A matched worker uses the same row number as their saved pair.
        // Unmatched workers start the search together, so they share one row.
        let unmatchedRow = matchingSize
        var neighbors = Array(repeating: Set<Vertex>(), count: coversLeft ? 0 : matchingSize + 1)
        func check(_ edge: Edge, from vertex: Vertex, to next: Vertex, onLeft: Bool) throws {
            guard (onLeft ? right : left).contains(next) else { throw VerificationError.invalidPartition }
            try cancellation.check()
            let (a, b) = onLeft ? (vertex, next) : (next, vertex)
            let position = matching.positions[a]
            try cancellation.check()
            if !coversLeft {
                // Reachability depends on pairs, but only the exact saved offer can certify one.
                neighbors[position ?? unmatchedRow].insert(b)
                try cancellation.check()
            }
            guard let index = position, !found[index] else { return }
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
                    let source = graph.source(of: edge)
                    try cancellation.check()
                    guard let source, source == vertex else { throw VerificationError.invalidPartition }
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
        let reached = try Graphs.reachableVertices(startingWith: [unmatchedRow]) { row, visit in
            try cancellation.check()
            // Once every right vertex is reached, no row can add a new job.
            guard cover.count < right.count else { return }
            for b in neighbors[row] {
                try cancellation.check()
                guard cover.insert(b).inserted else { continue }
                try cancellation.check()
                guard let mate = matching.positions[b] else { throw VerificationError.augmentingPath }
                try cancellation.check()
                visit(mate)
            }
        }

        // The saved pairs always store the left endpoint first, even for reversed offers.
        for index in matching.links.indices {
            try cancellation.check()
            if !reached.contains(index) { cover.insert(matching.links[index].source) }
        }
        try cancellation.check()
        guard cover.count == matchingSize else { throw VerificationError.augmentingPath }
        return cover
    }
}
