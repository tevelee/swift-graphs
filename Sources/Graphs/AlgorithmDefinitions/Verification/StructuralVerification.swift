extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Checks that every vertex occurs exactly once and every edge joins opposite sides.
    /// Includes isolated vertices and accepts either orientation of each edge.
    /// - Complexity: O(V + E) expected time and O(V) space.
    public func verifyBipartition(left: some Sequence<VertexDescriptor>, right: some Sequence<VertexDescriptor>) throws {
        var sides: [VertexDescriptor: BipartitePartition] = [:]
        for vertex in left {
            guard sides.updateValue(.left, forKey: vertex) == nil else { throw VerificationError.invalidPartition }
        }
        for vertex in right {
            guard sides.updateValue(.right, forKey: vertex) == nil else { throw VerificationError.invalidPartition }
        }
        guard sides.count == vertexCount else { throw VerificationError.invalidPartition }
        for vertex in vertices() {
            guard let side = sides[vertex] else { throw VerificationError.invalidPartition }
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), sides[next] == side.opposite else { throw VerificationError.invalidPartition }
            }
        }
        if hasRunOut { throw CancellationError() }
    }

    /// Checks an odd cycle ignoring edge direction. List each vertex once, with implicit closure.
    /// A single vertex requires a self-loop. A valid witness proves that no bipartition exists.
    /// - Complexity: O(V + E) expected time and O(V) space.
    public func verifyOddCycle(_ vertices: [VertexDescriptor]) throws {
        guard !vertices.count.isMultiple(of: 2) else { throw VerificationError.invalidCycle }
        try verifyCycle(vertices, ignoringDirection: true)
    }

    func respectsTopologicalOrder(_ order: [VertexDescriptor]) -> Bool {
        guard !hasRunOut, order.count == vertexCount else { return false }
        var rank = [VertexDescriptor: Int](minimumCapacity: order.count)
        for (index, vertex) in order.enumerated() {
            guard !hasRunOut, rank.updateValue(index, forKey: vertex) == nil else { return false }
        }
        for vertex in vertices() {
            guard !hasRunOut, let start = rank[vertex] else { return false }
            for edge in outgoingEdges(of: vertex) {
                guard !hasRunOut, let next = destination(of: edge), let end = rank[next], start < end else { return false }
            }
        }
        return !hasRunOut
    }

    fileprivate func verifyCycle(_ cycle: [VertexDescriptor], ignoringDirection: Bool) throws {
        guard let first = cycle.first, Set(cycle).count == cycle.count else { throw VerificationError.invalidCycle }
        var missing = Dictionary(uniqueKeysWithValues: zip(cycle, cycle.dropFirst() + [first]))
        guard Set(missing.keys).isSubset(of: vertices()) else { throw VerificationError.invalidCycle }
        for vertex in cycle {
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge) else { throw VerificationError.invalidCycle }
                if missing[vertex] == next { missing.removeValue(forKey: vertex) }
                if ignoringDirection && missing[next] == vertex { missing.removeValue(forKey: next) }
            }
        }
        if hasRunOut { throw CancellationError() }
        guard missing.isEmpty else { throw VerificationError.invalidCycle }
    }
}

extension TopologicalSortResult {
    /// Checks the complete order on success or the directed cycle on failure.
    /// A cyclic result makes no claim about the order of its other vertices.
    /// - Complexity: O(V + E) expected time and O(V) space.
    public func verify<G: IncidenceGraph & VertexListGraph>(in graph: G) throws where G.VertexDescriptor == Vertex {
        if hasCycle { return try graph.verifyCycle(cycleVertices, ignoringDirection: false) }
        guard cycleVertices.isEmpty else { throw VerificationError.invalidCycle }
        let valid = graph.respectsTopologicalOrder(sortedVertices)
        if graph.hasRunOut { throw CancellationError() }
        guard valid else { throw VerificationError.invalidOrder }
    }
}
