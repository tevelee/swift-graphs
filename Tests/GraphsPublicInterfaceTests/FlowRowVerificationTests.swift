import Graphs
import Testing

struct FlowRowVerificationTests {
    private final class Rows: IncidenceGraph, VertexListGraph {
        let listing = AnyIterator([0, 1, 0, 2].makeIterator())
        var opened: [Int] = []
        var row = [0, 0]
        var destinations: [Int] = []
        var repeatInNextRow = false
        var vertexCount: Int { 3 }
        func vertices() -> AnyIterator<Int> { listing }
        func outDegree(of vertex: Int) -> Int { vertex == 0 || (repeatInNextRow && vertex == 1) ? row.count : 0 }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            opened.append(vertex)
            return AnyIterator((outDegree(of: vertex) > 0 ? row : []).makeIterator())
        }
        func source(of edge: Int) -> Int? { edge == 2 ? 1 : 0 }
        func destination(of edge: Int) -> Int? {
            destinations.append(edge)
            return 1
        }
    }

    private let saved = MaximumFlowResult(
        flowValue: 6,
        edgeFlows: [0: 6],
        residualCapacities: [0: 0],
        cutEdges: [0, 0],
        sourceSideVertices: [0, 2],
        sinkSideVertices: [1]
    )

    @Test func rowsIncludeParallelPipesAndIsolatedPumps() throws {
        let pipes = Rows()
        try saved.verify(in: pipes, from: 0, to: 1, capacity: .uniform(3))
        #expect(pipes.destinations == [0])
        #expect(pipes.opened.sorted() == [0, 1, 2])
        let edits: [([Int], VerificationError)] = [([0], .invalidCapacity), ([0, 0, 1], .invalidFlow), ([0, 0, 2], .invalidFlow)]
        for (row, error) in edits {
            let changed = Rows()
            changed.row = row
            #expect(throws: error) {
                try saved.verify(in: changed, from: 0, to: 1, capacity: .uniform(3))
            }
        }
    }

    @Test func wrongRowStopsBeforeReadingTheDestination() {
        let pipes = Rows()
        pipes.row = [2]
        #expect(throws: VerificationError.invalidFlow) {
            try saved.verify(in: pipes, from: 0, to: 1, capacity: .uniform(3))
        }
        #expect(pipes.destinations.isEmpty)
    }

    @Test func repeatedDescriptorStillHasToBelongToItsRow() {
        let pipes = Rows()
        pipes.row = [0]
        pipes.repeatInNextRow = true
        // The two occurrences would otherwise add up to the saved capacity.
        #expect(throws: VerificationError.invalidFlow) {
            try saved.verify(in: pipes, from: 0, to: 1, capacity: .uniform(3))
        }
    }

    private struct Listed: IncidenceGraph, VertexListGraph, EdgeListGraph {
        var start = 0
        func vertices() -> [Int] { [0, 1, 2] }
        func edges() -> [Int] { [0, 0] }
        func outgoingEdges(of vertex: Int) -> [Int] {
            Issue.record("Use the edge list")
            return []
        }
        func source(of edge: Int) -> Int? { start }
        func destination(of edge: Int) -> Int? {
            if start == 3 { Issue.record("Read past an unlisted source") }
            return 1
        }
    }

    @Test func unlistedSourceStopsBeforeReadingTheDestination() {
        #expect(throws: VerificationError.invalidFlow) {
            try saved.verify(in: Listed(start: 3), from: 0, to: 1, capacity: .uniform(3))
        }
    }

    private struct ListedRoad: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
        func vertices() -> [Int] { [0, 1, 2] }
        func edges() -> [Int] { [0] }
        func outgoingEdges(of vertex: Int) -> [Int] { [] }
        func edgeIdentity(of edge: Int) -> Int { 0 }
        func source(of edge: Int) -> Int? { 3 }
        func destination(of edge: Int) -> Int? {
            Issue.record("Expanded an undirected edge with an unlisted source")
            return 3
        }
    }

    @Test func unlistedSourceStopsBeforeExpandingAnUndirectedEdge() {
        #expect(throws: VerificationError.invalidFlow) {
            try saved.verify(in: ListedRoad(), from: 0, to: 1, capacity: .uniform(3))
        }
    }

    @Test func genericCallStillPrefersTheEdgeList() throws {
        func check<G: IncidenceGraph<Int, Int> & VertexListGraph>(_ graph: G) throws {
            let verify: (G, Int, Int, CostDefinition<G, Int>) throws -> Void = saved.verify(in:from:to:capacity:)
            try verify(graph, 0, 1, .uniform(3))
        }
        try check(Listed())
        try check(Rows())
    }

    private struct Roads: UndirectedIncidenceGraph, VertexListGraph {
        var exposesBothIncidences = true
        func vertices() -> [Int] { [0, 1, 2] }
        func outgoingEdges(of vertex: Int) -> [Int] {
            [[0, 0, 2], [1, 1], [3, 4, 4, 4, 4]][vertex]
        }
        func source(of edge: Int) -> Int? { [0, 1, 0, 2, 2][edge] }
        func destination(of edge: Int) -> Int? { [1, 0, 2, 0, 2][edge] }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
    }

    @Test func bothDirectionsContributeButLoopsCountOncePerPair() throws {
        func flow(_ circulation: Int, loopCapacity: Int = 6) -> MaximumFlowResult<Int, Int, Int> {
            MaximumFlowResult(
                flowValue: 6,
                edgeFlows: [0: 6, 1: 0, 2: circulation, 3: circulation, 4: 0],
                residualCapacities: [0: 0, 1: 6, 2: 3 - circulation, 3: 3 - circulation, 4: loopCapacity],
                cutEdges: [0, 0],
                sourceSideVertices: [0, 2],
                sinkSideVertices: [1]
            )
        }
        try flow(0).verify(in: Roads(), from: 0, to: 1, capacity: .uniform(3))
        #expect(throws: VerificationError.invalidFlow) {
            try flow(1).verify(in: Roads(), from: 0, to: 1, capacity: .uniform(3))
        }
        // A view that breaks pairs exposes independent directed arcs.
        try flow(1, loopCapacity: 12).verify(in: Roads(exposesBothIncidences: false), from: 0, to: 1, capacity: .uniform(3))
    }

    // Only the saved entry carrying positive flow cancels its lookup. The live
    // descriptors and the reverse direction can be read in either order.
    private struct Direction: Hashable {
        let start: Int
        var saved = false

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.start == rhs.start else { return false }
            if lhs.saved != rhs.saved { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }

        func hash(into hasher: inout Hasher) { hasher.combine(start) }
    }

    private class Pipe: UndirectedIncidenceGraph, VertexListGraph {
        var lateIdentities = 0
        func vertices() -> [Int] { [0, 1] }
        func outgoingEdges(of vertex: Int) -> [Direction] { [Direction(start: vertex)] }
        func source(of edge: Direction) -> Int? { edge.start }
        func destination(of edge: Direction) -> Int? { 1 - edge.start }
        func edgeIdentity(of edge: Direction) -> Int {
            if Task.isCancelled { lateIdentities += 1 }
            return 0
        }
    }

    private final class ListedPipe: Pipe, EdgeListGraph {
        func edges() -> [Direction] { [Direction(start: 0)] }
    }

    @Test(arguments: [false, true])
    func cancelledAmountLookupSkipsThePipeIdentity(listed: Bool) async throws {
        try await Task {
            let forward = Direction(start: 0)
            let reverse = Direction(start: 1)
            let flow = MaximumFlowResult(
                flowValue: 1,
                edgeFlows: [Direction(start: 0, saved: true): 1, reverse: 0],
                residualCapacities: [forward: 0, reverse: 1],
                cutEdges: [forward],
                sourceSideVertices: [0],
                sinkSideVertices: [1]
            )
            func check<G: Pipe>(_ graph: G) throws {
                #expect(throws: CancellationError.self) {
                    try graph.withTaskCancellation { view in
                        try flow.verify(in: view, from: 0, to: 1, capacity: .uniform(1))
                    }
                }
                #expect(graph.lateIdentities == 0)
                try flow.verify(in: graph, from: 0, to: 1, capacity: .uniform(1))
                #expect(graph.lateIdentities > 0)
            }
            if listed { try check(ListedPipe()) } else { try check(Pipe()) }
        }.value
    }

    @Test func filteredSinglePassVerticesKeepBothDirectedLoopOccurrences() throws {
        let roads = SinglePassRoads()
        let directed = roads.filterEdges { $0 != 1 }
        let result = MaximumFlowResult(
            flowValue: 1,
            edgeFlows: [0: 1, 2: 0, 3: 0],
            residualCapacities: [0: 0, 2: 1, 3: 1],
            cutEdges: [0],
            sourceSideVertices: [0],
            sinkSideVertices: [1]
        )
        try result.verify(in: directed, from: 0, to: 1, capacity: .uniform(1))
        #expect(roads.listings == 1)
    }

    private final class SinglePassRoads: UndirectedIncidenceGraph, VertexListGraph {
        let listing = AnyIterator([0, 1].makeIterator())
        var listings = 0
        var vertexCount: Int { 2 }
        func vertices() -> AnyIterator<Int> {
            listings += 1
            return listing
        }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0, 2, 3] : [1] }
        func source(of edge: Int) -> Int? { edge == 1 ? 1 : 0 }
        func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
    }

    @Test func cancellationStopsBeforeTheNextOccurrence() async {
        let saved = saved
        await Task {
            let pipes = Rows()
            var reads = 0
            #expect(throws: CancellationError.self) {
                try pipes.withTaskCancellation { graph in
                    try saved.verify(
                        in: graph,
                        from: 0,
                        to: 1,
                        capacity: .edge { _ in
                            reads += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                            return 3
                        }
                    )
                }
            }
            #expect(reads == 1)
            #expect(pipes.opened.last == 0)
        }.value
    }
}
