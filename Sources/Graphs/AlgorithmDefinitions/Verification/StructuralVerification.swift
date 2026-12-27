// Certificate positions let us reject repeats without hashing each vertex a second time.
@usableFromInline
struct VertexListing {
    @usableFromInline var seen: [Bool]

    @inlinable
    init(count: Int) {
        seen = Array(repeating: false, count: count)
    }

    @inlinable
    mutating func record(_ position: Int) -> Bool {
        guard !seen[position] else { return false }
        seen[position] = true
        return true
    }

    @inlinable
    var isComplete: Bool { !seen.contains(false) }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Checks that the two sides together contain each vertex exactly once and every edge joins opposite sides.
    /// Repeating a vertex in the graph listing does not require another assignment.
    /// Includes isolated vertices and accepts either orientation of each edge.
    /// - Complexity: O(V + E) expected time and O(V) space.
    @inlinable
    public func verifyBipartition(left: some Sequence<VertexDescriptor>, right: some Sequence<VertexDescriptor>) throws {
        let cancellation = GraphCancellation(Self.self)
        var positions: [VertexDescriptor: Int] = [:]
        func record(_ input: some Sequence<VertexDescriptor>) throws {
            for vertex in cancellation.elements(input) {
                let previous = positions.updateValue(positions.count, forKey: vertex)
                try cancellation.check()
                guard previous == nil else { throw VerificationError.invalidPartition }
            }
            try cancellation.check()
        }
        try record(left)
        let leftCount = positions.count
        try record(right)

        // Counting a filtered view separately can exhaust its only vertex listing.
        var listing = VertexListing(count: positions.count)
        for vertex in vertices() {
            try cancellation.check()
            let start = positions[vertex]
            try cancellation.check()
            guard let start else { throw VerificationError.invalidPartition }
            guard listing.record(start) else { continue }
            let onLeft = start < leftCount
            for edge in outgoingEdges(of: vertex) {
                try cancellation.check()
                let next = destination(of: edge)
                try cancellation.check()
                guard let next else { throw VerificationError.invalidPartition }
                let end = positions[next]
                try cancellation.check()
                guard let end, (end < leftCount) != onLeft else { throw VerificationError.invalidPartition }
            }
        }
        try cancellation.check()
        guard listing.isComplete else { throw VerificationError.invalidPartition }
    }

    /// Checks an odd cycle ignoring edge direction. List each vertex once, with implicit closure.
    /// A single vertex requires a self-loop. A valid witness proves that no bipartition exists.
    /// Each cycle vertex supplies at most one outgoing row. Reading stops once
    /// both adjacent steps are known, even when another row established one of them.
    /// - Complexity: O(V + E) expected time and O(V) space.
    @inlinable
    public func verifyOddCycle(_ vertices: [VertexDescriptor]) throws {
        try GraphCancellation(Self.self).check()
        guard !vertices.count.isMultiple(of: 2) else { throw VerificationError.invalidCycle }
        try verifyCycle(vertices, ignoringDirection: true)
    }

    @inlinable
    func respectsTopologicalOrder(_ order: [VertexDescriptor], expectedIncidences: Int? = nil) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        var rank = [VertexDescriptor: Int](minimumCapacity: order.count)
        for (index, vertex) in order.enumerated() {
            guard !cancellation.hasRunOut, rank.updateValue(index, forKey: vertex) == nil else { return false }
        }
        var listing = VertexListing(count: order.count)
        var scanned = 0
        for vertex in vertices() {
            guard !cancellation.hasRunOut, let start = rank[vertex] else { return false }
            // The order must be unique. A repeated listing refers to the same outgoing row.
            guard listing.record(start) else { continue }
            for edge in outgoingEdges(of: vertex) {
                guard !cancellation.hasRunOut, let next = destination(of: edge),
                    !cancellation.hasRunOut, let end = rank[next], start < end
                else { return false }
                scanned += 1
            }
        }
        if let expectedIncidences, scanned != expectedIncidences { return false }
        return !cancellation.hasRunOut && listing.isComplete
    }

    @inlinable
    func verifyCycle(_ cycle: [VertexDescriptor], ignoringDirection: Bool) throws {
        let cancellation = GraphCancellation(Self.self)
        try cancellation.check()
        guard !cycle.isEmpty else { throw VerificationError.invalidCycle }
        var unlisted = Set<VertexDescriptor>(minimumCapacity: cycle.count)
        for vertex in cycle {
            let inserted = unlisted.insert(vertex).inserted
            try cancellation.check()
            guard inserted else { throw VerificationError.invalidCycle }
        }
        for vertex in vertices() {
            try cancellation.check()
            unlisted.remove(vertex)
            try cancellation.check()
            if unlisted.isEmpty { break }
        }
        try cancellation.check()
        guard unlisted.isEmpty else { throw VerificationError.invalidCycle }

        // Slot i witnesses the step from cycle[i] to its successor, including the closing step.
        // An odd cycle can prove either adjacent step in this row, even on a directed graph.
        var found = Array(repeating: false, count: cycle.count)
        for index in cycle.indices {
            let previous = index == 0 ? cycle.count - 1 : index - 1
            let next = index + 1 == cycle.count ? 0 : index + 1
            if found[index] && (!ignoringDirection || found[previous]) { continue }
            try cancellation.check()
            for edge in outgoingEdges(of: cycle[index]) {
                try cancellation.check()
                let endpoint = destination(of: edge)
                try cancellation.check()
                guard let endpoint else { throw VerificationError.invalidCycle }
                if !found[index] {
                    found[index] = endpoint == cycle[next]
                    try cancellation.check()
                }
                if ignoringDirection && !found[previous] {
                    found[previous] = endpoint == cycle[previous]
                    try cancellation.check()
                }
                if found[index] && (!ignoringDirection || found[previous]) { break }
            }
            try cancellation.check()
            // A directed step has only this row. An undirected step can use either
            // endpoint, so it becomes final once the second endpoint has been read.
            if ignoringDirection {
                if index > 0 && !found[previous] { throw VerificationError.invalidCycle }
            } else if !found[index] {
                throw VerificationError.invalidCycle
            }
        }
        guard found[cycle.count - 1] else { throw VerificationError.invalidCycle }
    }
}

extension TopologicalSortResult {
    /// Checks the complete order on success or the directed cycle on failure.
    /// A cyclic result makes no claim about the order of its other vertices.
    /// Each cycle row is read only until the edge to its successor is found.
    /// - Complexity: O(V + E) expected time and O(V) space.
    @inlinable
    public func verify<G: IncidenceGraph & VertexListGraph>(in graph: G) throws where G.VertexDescriptor == Vertex {
        if hasCycle { return try graph.verifyCycle(cycleVertices, ignoringDirection: false) }
        try GraphCancellation(G.self).check()
        guard cycleVertices.isEmpty else { throw VerificationError.invalidCycle }
        let valid = graph.respectsTopologicalOrder(sortedVertices)
        if graph.hasRunOut { throw CancellationError() }
        guard valid else { throw VerificationError.invalidOrder }
    }
}
