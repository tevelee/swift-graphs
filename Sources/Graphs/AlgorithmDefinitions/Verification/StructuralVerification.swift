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
    /// Pass the pair returned by `bipartition()` or supply two sequences. Each side is read at most once.
    /// Repeating a vertex in the graph listing does not require another assignment.
    /// Includes isolated vertices and accepts either orientation of each edge.
    /// - Complexity: O(V + E) expected time and O(V) space with linear incidence traversal.
    ///   Unindexed COO storage takes O(V + S) expected time for S allocated slots, including removed edges.
    @inlinable
    public func verify(bipartition sides: (left: some Sequence<VertexDescriptor>, right: some Sequence<VertexDescriptor>)) throws {
        let (left, right) = sides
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

        try verifyPartition(positions) { ($0 < leftCount) != ($1 < leftCount) }
    }

    // Positions identify individual vertices, even when several share one color or side.
    @inlinable
    func verifyPartition(_ positions: [VertexDescriptor: Int], accepting: (Int, Int) -> Bool) throws {
        let cancellation = GraphCancellation(Self.self)
        if let valid = checkStoredEdges(positions, accepting: accepting) {
            guard valid else { throw VerificationError.invalidPartition }
            return
        }

        // Counting a filtered view separately can exhaust its only vertex listing.
        var listing = VertexListing(count: positions.count)
        for vertex in vertices() {
            try cancellation.check()
            let start = positions[vertex]
            try cancellation.check()
            guard let start else { throw VerificationError.invalidPartition }
            guard listing.record(start) else { continue }
            for edge in outgoingEdges(of: vertex) {
                try cancellation.check()
                let next = verifiedDestination(of: edge, from: vertex, cancellation: cancellation)
                try cancellation.check()
                guard let next else { throw VerificationError.invalidPartition }
                let end = positions[next]
                try cancellation.check()
                guard let end else { throw VerificationError.invalidPartition }
                let valid = accepting(start, end)
                try cancellation.check()
                guard valid else { throw VerificationError.invalidPartition }
            }
        }
        try cancellation.check()
        guard listing.isComplete else { throw VerificationError.invalidPartition }
    }

    /// Checks an odd cycle ignoring edge direction. List each vertex once, with implicit closure.
    /// A single vertex requires a self-loop. A valid witness proves that no bipartition exists.
    /// Each cycle vertex supplies at most one outgoing row. Reading stops once
    /// both adjacent steps are known, even when another row established one of them.
    /// - Complexity: O(V + E) expected time and O(V) space with linear incidence traversal.
    ///   Unindexed COO storage takes O(V + S) expected time for S allocated slots, including removed edges.
    @inlinable
    public func verify(oddCycle vertices: [VertexDescriptor]) throws {
        try GraphCancellation(Self.self).check()
        guard !vertices.count.isMultiple(of: 2) else { throw VerificationError.invalidCycle }
        try verifyCycle(vertices, ignoringDirection: true)
    }

    // A row alone cannot establish the source of a live edge. Each lookup and
    // the equality check can cancel before we ask for the other endpoint.
    @inlinable
    func verifiedDestination(of edge: EdgeDescriptor, from vertex: VertexDescriptor, cancellation: GraphCancellation) -> VertexDescriptor? {
        guard let start = source(of: edge), !cancellation.hasRunOut, start == vertex, !cancellation.hasRunOut else { return nil }
        return destination(of: edge)
    }

    @inlinable
    func respectsTopologicalOrder(_ order: [VertexDescriptor], expectedIncidences: Int? = nil) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        var rank = [VertexDescriptor: Int](minimumCapacity: order.count)
        for (index, vertex) in order.enumerated() {
            guard !cancellation.hasRunOut, rank.updateValue(index, forKey: vertex) == nil else { return false }
        }
        if let valid = checkStoredEdges(rank, expectedIncidences: expectedIncidences, accepting: <) { return valid }
        var listing = VertexListing(count: order.count)
        var scanned = 0
        for vertex in vertices() {
            guard !cancellation.hasRunOut, let start = rank[vertex] else { return false }
            // The order must be unique. A repeated listing refers to the same outgoing row.
            guard listing.record(start) else { continue }
            for edge in outgoingEdges(of: vertex) {
                guard !cancellation.hasRunOut, let next = verifiedDestination(of: edge, from: vertex, cancellation: cancellation),
                    !cancellation.hasRunOut, let end = rank[next], start < end
                else { return false }
                scanned += 1
            }
        }
        if let expectedIncidences, scanned != expectedIncidences { return false }
        return !cancellation.hasRunOut && listing.isComplete
    }

    // Lists without an incidence index can check both positions directly.
    // Validate the listing separately so isolated and repeated vertices still count.
    @inlinable
    func checkStoredEdges(
        _ positions: [VertexDescriptor: Int],
        expectedIncidences: Int? = nil,
        accepting: (Int, Int) -> Bool
    ) -> Bool? {
        guard let scan = endpointScan else { return nil }
        var listing = VertexListing(count: positions.count)
        for vertex in vertices() {
            guard let index = positions[vertex] else { return false }
            _ = listing.record(index)
        }
        guard listing.isComplete else { return false }
        var scanned = 0
        let invalid = scan { source, destination in
            guard let start = positions[source], let end = positions[destination] else { return true }
            scanned += 1
            return !accepting(start, end)
        }
        if let expectedIncidences, scanned != expectedIncidences { return false }
        return !invalid
    }

    // A flat store can supply the steps in any order. Keep only the ones still needed.
    @inlinable
    func containsCycleSteps(_ cycle: [VertexDescriptor], ignoringDirection: Bool, scan: EndpointScan<VertexDescriptor>) -> Bool {
        var missing = Set<SimpleEdge<VertexDescriptor>>(minimumCapacity: cycle.count)
        for index in cycle.indices {
            let next = index + 1 == cycle.count ? 0 : index + 1
            missing.insert(SimpleEdge(source: cycle[index], destination: cycle[next]))
        }
        return scan { source, destination in
            missing.remove(SimpleEdge(source: source, destination: destination))
            if ignoringDirection { missing.remove(SimpleEdge(source: destination, destination: source)) }
            return missing.isEmpty
        }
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

        if let scan = endpointScan {
            guard containsCycleSteps(cycle, ignoringDirection: ignoringDirection, scan: scan) else { throw VerificationError.invalidCycle }
            return
        }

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
                let endpoint = verifiedDestination(of: edge, from: cycle[index], cancellation: cancellation)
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

extension GraphColoring {
    /// Checks that the saved assignments form a proper coloring of the supplied graph.
    ///
    /// The saved vertex order must list every assigned vertex exactly once. Every graph vertex,
    /// including each isolate, needs a color. Each edge must join different colors in either direction.
    /// This ignores the original `isProper` flag and makes no claim about the minimum number of colors.
    /// - Throws: `VerificationError.invalidPartition` for invalid color classes, or `CancellationError`
    ///   when interrupted through a cancellation-aware graph.
    /// - Complexity: O(V + E) expected time and O(V) space with linear incidence traversal.
    ///   Unindexed COO storage takes O(V + S) expected time for S allocated slots, including removed edges.
    @inlinable
    public func verify<G: IncidenceGraph & VertexListGraph>(in graph: G) throws where G.VertexDescriptor == Vertex {
        let cancellation = GraphCancellation(G.self)
        try cancellation.check()
        guard vertices.count == vertexColors.count else { throw VerificationError.invalidPartition }
        var positions = [Vertex: Int](minimumCapacity: vertices.count)
        var colors: [Color] = []
        colors.reserveCapacity(vertices.count)
        for vertex in vertices {
            try cancellation.check()
            let color = vertexColors[vertex]
            try cancellation.check()
            guard let color else { throw VerificationError.invalidPartition }
            let previous = positions.updateValue(colors.count, forKey: vertex)
            try cancellation.check()
            guard previous == nil else { throw VerificationError.invalidPartition }
            colors.append(color)
        }
        try graph.verifyPartition(positions) { colors[$0] != colors[$1] }
    }
}

extension TopologicalSortResult {
    /// Checks the complete order on success or the directed cycle on failure.
    /// A cyclic result makes no claim about the order of its other vertices.
    /// Each cycle row is read only until the edge to its successor is found.
    /// - Complexity: O(V + E) expected time and O(V) space with linear incidence traversal.
    ///   Unindexed COO storage takes O(V + S) expected time for S allocated slots, including removed edges.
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
