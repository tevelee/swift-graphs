import Graphs
import Testing

struct SinglePassVerificationTests {
    private struct Input: VertexListGraph, IncidenceGraph {
        var listing = AnyIterator([0, 1, 2].makeIterator())
        var links = [(0, 1), (2, 1)]
        func vertices() -> AnyIterator<Int> { listing }
        var vertexCount: Int { 3 }
        func outgoingEdges(of v: Int) -> [Int] { links.indices.filter { links[$0].0 == v } }
        func source(of edge: Int) -> Int? { links[edge].0 }
        func destination(of edge: Int) -> Int? { links[edge].1 }
    }

    // Counting the vertices of a filtered view consumes its base's only listing.
    @Test func aFilteredOrderStillChecksEveryEdge() throws {
        func check(_ order: [Int]) throws {
            let graph = Input().filterVertices { _ in true }
            try TopologicalSortResult(sortedVertices: order).verify(in: graph)
        }
        try check([0, 2, 1])
        for order in [[0, 1, 2], [0, 1, 7], [0, 1], [0, 2, 1, 7]] {
            #expect(throws: VerificationError.invalidOrder) { try check(order) }
        }
    }

    @Test func aFilteredPartitionStillChecksEveryEdge() throws {
        func check(_ left: [Int], _ right: [Int]) throws {
            let graph = Input().filterVertices { _ in true }
            try graph.verify(bipartition: (left: left, right: right))
        }
        try check([0, 2], [1])
        #expect(throws: VerificationError.invalidPartition) { try check([0], [1, 2]) }
        #expect(throws: VerificationError.invalidPartition) { try check([0, 7], [1]) }
        #expect(throws: VerificationError.invalidPartition) { try check([0, 2], [1, 7]) }
    }

    @Test func repeatedVerticesCannotStandInForAnIsolate() {
        let order = TopologicalSortResult(sortedVertices: [0, 2, 1])
        for a in 0 ..< 3 {
            for b in 0 ..< 3 {
                for c in 0 ..< 3 {
                    let vertices = [a, b, c]
                    func graph() -> Input {
                        Input(listing: AnyIterator(vertices.makeIterator()), links: [(0, 1)])
                    }
                    let valid = Set(vertices) == [0, 1, 2]
                    let ordered = (try? order.verify(in: graph())) != nil
                    let partitioned = (try? graph().verify(bipartition: (left: [0, 2], right: [1]))) != nil
                    #expect(ordered == valid, "Order checked against \(vertices)")
                    #expect(partitioned == valid, "Partition checked against \(vertices)")
                }
            }
        }
    }

    @Test func filteredCertificatesAgreeWithAllThreeVertexGraphs() {
        let vertices = [0, 1, 2]
        let pairs = vertices.flatMap { a in vertices.map { (a, $0) } }
        let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        for mask in 0 ..< (1 << pairs.count) {
            let links = pairs.indices.filter { mask & (1 << $0) != 0 }.map { pairs[$0] }
            for order in orders {
                let expected = links.allSatisfy { order.firstIndex(of: $0.0)! < order.firstIndex(of: $0.1)! }
                let graph = Input(links: links).filterVertices { _ in true }
                let accepted = (try? TopologicalSortResult(sortedVertices: order).verify(in: graph)) != nil
                if accepted != expected {
                    Issue.record("Graph \(links), order \(order), expected \(expected)")
                    return
                }
            }
            for split in 0 ..< (1 << vertices.count) {
                func onLeft(_ v: Int) -> Bool { split & (1 << v) != 0 }
                let expected = links.allSatisfy { onLeft($0.0) != onLeft($0.1) }
                let graph = Input(links: links).filterVertices { _ in true }
                let accepted = (try? graph.verify(bipartition: (left: vertices.filter(onLeft), right: vertices.filter { !onLeft($0) }))) != nil
                if accepted != expected {
                    Issue.record("Graph \(links), split \(split), expected \(expected)")
                    return
                }
            }
        }
    }

    @Test(arguments: [false, true])
    func aCycleStopsAtTheLastRequiredIncidence(odd: Bool) throws {
        var opened: [Int] = []
        var consumed: [Int] = []
        let graph = LazyIncidenceGraph { (source: Int) -> AnyIterator<Int> in
            opened.append(source)
            var row = [[1, 2, 0], [2, 1], [0, 2]][source].makeIterator()
            return AnyIterator {
                guard let next = row.next() else { return nil }
                consumed.append(next)
                return next
            }
        }.withVertices([0, 0, 1, 2])

        if odd {
            try graph.verify(oddCycle: [0, 1, 2])
            #expect(opened == [0, 1])
            #expect(consumed == [1, 2, 2])
        } else {
            let order = TopologicalSortResult(sortedVertices: [Int](), hasCycle: true, cycleVertices: [0, 1, 2])
            try order.verify(in: graph)
            #expect(opened == [0, 1, 2])
            #expect(consumed == [1, 2, 0])
        }
    }

    @Test(arguments: [false, true])
    func aMissingStepStopsAtItsLastPossibleRow(odd: Bool) {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (source: Int) in
            opened.append(source)
            return [source]
        }.withVertices([0, 1, 2])

        #expect(throws: VerificationError.invalidCycle) {
            if odd {
                try graph.verify(oddCycle: [0, 1, 2])
            } else {
                let order = TopologicalSortResult(sortedVertices: [Int](), hasCycle: true, cycleVertices: [0, 1, 2])
                try order.verify(in: graph)
            }
        }
        #expect(opened == (odd ? [0, 1] : [0]))
    }

    @Test func aLoopNeedsOnlyOneIncidence() throws {
        var reads = 0
        let graph = LazyIncidenceGraph { (vertex: Int) in
            [vertex, vertex].lazy.map { next in
                reads += 1
                return next
            }
        }.withVertices([0])
        try graph.verify(oddCycle: [0])
        #expect(reads == 1)
    }

    @Test func aCycleChecksMembershipBeforeOpeningRows() throws {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (source: Int) in
            opened.append(source)
            return [(source + 1) % 3]
        }.withVertices([0, 1, 1])
        #expect(throws: VerificationError.invalidCycle) { try graph.verify(oddCycle: [0, 1, 2]) }
        #expect(opened.isEmpty)
    }

    @Test(arguments: [false, true])
    func interruptedMembershipCheckDoesNotRejectAValidCycle(odd: Bool) async {
        await Task {
            let input = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            let completed = try? input.withTaskCancellation { base in
                let graph = base.filterVertices { _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return true
                }
                #expect(throws: CancellationError.self) {
                    if odd {
                        try graph.verify(oddCycle: [0, 1, 2])
                    } else {
                        let cycle = TopologicalSortResult(sortedVertices: [Int](), hasCycle: true, cycleVertices: [0, 1, 2])
                        try cycle.verify(in: graph)
                    }
                }
                return true
            }
            #expect(completed == nil)
        }.value
    }

    @Test func interruptedSideStopsBeforeTheNextInput() async {
        await Task {
            var reads: [Int] = []
            let left = [0, 2].lazy.map { vertex in
                reads.append(vertex)
                withUnsafeCurrentTask { $0?.cancel() }
                return vertex
            }
            let right = [1].lazy.map { vertex in
                reads.append(vertex)
                return vertex
            }
            let completed = try? Input().withTaskCancellation { graph in
                #expect(throws: CancellationError.self) {
                    try graph.verify(bipartition: (left: left, right: right))
                }
                return true
            }
            #expect(completed == nil)
            #expect(reads == [0])
        }.value
    }
}

extension SinglePassVerificationTests {
    private func repeatedListing() -> Input {
        Input(listing: AnyIterator([0, 1, 2, 2, 0].makeIterator()), links: [(0, 1)])
    }

    @Test func aRepeatedIsolateCannotBeAssignedToBothSides() throws {
        var assigned: [Int] = []
        let result = repeatedListing().bipartiteView { vertex in
            assigned.append(vertex)
            return assigned.count.isMultiple(of: 2) ? .right : .left
        }
        let view = try #require(result)
        #expect(assigned == [0, 1, 2])
        #expect(Array(view.leftPartition()) == [0, 2])
        #expect(Array(view.rightPartition()) == [1])
    }

    @Test func computedBipartitionsVerifyAgainstARepeatedListing() throws {
        let bfs = try #require(repeatedListing().bipartition())
        let dfs = try #require(repeatedListing().bipartition(using: .dfs()))
        for result in [bfs, dfs] {
            try repeatedListing().verify(bipartition: result)
        }
    }

    @Test func onlyTheGraphListingMayRepeatVertices() {
        for (left, right) in [([0, 2, 2], [1]), ([0, 2], [1, 2]), ([0], [1]), ([0, 1], [2])] {
            #expect(throws: VerificationError.invalidPartition) {
                try repeatedListing().verify(bipartition: (left: left, right: right))
            }
        }
    }
}

extension SinglePassVerificationTests {
    private struct Key: Hashable {
        let id: Int
        var interrupts = false

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

        func hash(into hasher: inout Hasher) {
            if interrupts { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(id)
        }
    }

    enum InvalidPartition: CaseIterable {
        case duplicate, missingVertex, loop
    }

    @Test(arguments: InvalidPartition.allCases)
    func interruptedPartitionLookupIsNotEvidenceAgainstASide(_ fault: InvalidPartition) async {
        await Task {
            let vertex = Key(id: 0)
            let interrupted = Key(id: 0, interrupts: true)
            let listed = fault == .missingVertex ? Key(id: 1, interrupts: true) : vertex
            let graph = LazyIncidenceGraph { (_: Key) in [interrupted] }.withVertices([listed])
            let right: [Key] = fault == .duplicate ? [interrupted] : []
            let completed = try? graph.withTaskCancellation { view in
                #expect(throws: CancellationError.self) {
                    try view.verify(bipartition: (left: [vertex], right: right))
                }
                return true
            }
            #expect(completed == nil)
            #expect(throws: VerificationError.invalidPartition) {
                try graph.verify(bipartition: (left: [vertex], right: right))
            }
        }.value
    }

    @Test func cancellationPrecedesCycleShapeErrorsOnlyOnTheView() async {
        await Task {
            let graph = Input()
            let order = TopologicalSortResult(sortedVertices: [0, 1, 2], cycleVertices: [0])
            let completed = try? graph.withTaskCancellation { view in
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(throws: CancellationError.self) { try view.verify(oddCycle: [0, 1]) }
                #expect(throws: CancellationError.self) { try order.verify(in: view) }
                return true
            }
            #expect(completed == nil)
            #expect(throws: VerificationError.invalidCycle) { try graph.verify(oddCycle: [0, 1]) }
            #expect(throws: VerificationError.invalidCycle) { try order.verify(in: graph) }
        }.value
    }
}
