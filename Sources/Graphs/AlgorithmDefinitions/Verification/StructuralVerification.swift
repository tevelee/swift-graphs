extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Checks that every vertex occurs exactly once and every edge joins opposite sides.
    /// Includes isolated vertices and accepts either orientation of each edge.
    /// - Complexity: O(V + E) expected time and O(V) space.
    public func verifyBipartition(left: some Sequence<VertexDescriptor>, right: some Sequence<VertexDescriptor>) throws {
        let cancellation = GraphCancellation(Self.self)
        var sides: [VertexDescriptor: BipartitePartition] = [:]
        func record(_ input: some Sequence<VertexDescriptor>, on side: BipartitePartition) throws {
            for vertex in cancellation.elements(input) {
                guard sides.updateValue(side, forKey: vertex) == nil else { throw VerificationError.invalidPartition }
            }
            try cancellation.check()
        }
        try record(left, on: .left)
        try record(right, on: .right)

        // Counting a filtered view separately can exhaust its only vertex listing.
        var listed = 0
        for vertex in vertices() {
            try cancellation.check()
            guard let side = sides[vertex] else { throw VerificationError.invalidPartition }
            listed += 1
            for edge in outgoingEdges(of: vertex) {
                let next = destination(of: edge)
                try cancellation.check()
                guard let next, sides[next] == side.opposite else { throw VerificationError.invalidPartition }
            }
        }
        try cancellation.check()
        guard sides.count == listed else { throw VerificationError.invalidPartition }
    }

    /// Checks an odd cycle ignoring edge direction. List each vertex once, with implicit closure.
    /// A single vertex requires a self-loop. A valid witness proves that no bipartition exists.
    /// - Complexity: O(V + E) expected time and O(V) space.
    public func verifyOddCycle(_ vertices: [VertexDescriptor]) throws {
        guard !vertices.count.isMultiple(of: 2) else { throw VerificationError.invalidCycle }
        try verifyCycle(vertices, ignoringDirection: true)
    }

    func respectsTopologicalOrder(_ order: [VertexDescriptor], expectedIncidences: Int? = nil) -> Bool {
        guard !hasRunOut else { return false }
        var rank = [VertexDescriptor: Int](minimumCapacity: order.count)
        for (index, vertex) in order.enumerated() {
            guard !hasRunOut, rank.updateValue(index, forKey: vertex) == nil else { return false }
        }
        var listed = 0
        var scanned = 0
        for vertex in vertices() {
            guard !hasRunOut, let start = rank[vertex] else { return false }
            listed += 1
            for edge in outgoingEdges(of: vertex) {
                guard !hasRunOut, let next = destination(of: edge), let end = rank[next], start < end else { return false }
                scanned += 1
            }
        }
        if let expectedIncidences, scanned != expectedIncidences { return false }
        return !hasRunOut && listed == order.count
    }

    fileprivate func verifyCycle(_ cycle: [VertexDescriptor], ignoringDirection: Bool) throws {
        let cancellation = GraphCancellation(Self.self)
        try cancellation.check()
        guard let first = cycle.first else { throw VerificationError.invalidCycle }
        var missing = [VertexDescriptor: VertexDescriptor](minimumCapacity: cycle.count)
        for (index, vertex) in cycle.enumerated() {
            try cancellation.check()
            let next = index + 1 < cycle.count ? cycle[index + 1] : first
            guard missing.updateValue(next, forKey: vertex) == nil else { throw VerificationError.invalidCycle }
        }
        let listed = Set(missing.keys).isSubset(of: vertices())
        try cancellation.check()
        guard listed else { throw VerificationError.invalidCycle }
        for vertex in cycle {
            try cancellation.check()
            for edge in outgoingEdges(of: vertex) {
                let endpoint = destination(of: edge)
                try cancellation.check()
                guard let next = endpoint else { throw VerificationError.invalidCycle }
                if missing[vertex] == next { missing.removeValue(forKey: vertex) }
                if ignoringDirection && missing[next] == vertex { missing.removeValue(forKey: next) }
            }
        }
        try cancellation.check()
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
