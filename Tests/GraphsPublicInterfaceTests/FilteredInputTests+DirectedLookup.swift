import Graphs
import Testing

extension FilteredInputTests {
    @Test(arguments: FirstRead.allCases, [false, true])
    func directedLookupSharesOnlyItsOwnRow(first: FirstRead, reverse: Bool) {
        let input = SinglePass()
        var checked: [Int] = []
        let filtered = input.filterEdges { edge in
            checked.append(edge)
            return edge != 1
        }
        func exercise<G: EdgeLookupGraph & BidirectionalGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            if first == .incoming { _ = graph.inDegree(of: 0) }
            if first == .outgoing { _ = graph.outDegree(of: 0) }
            let copy = graph
            #expect(copy.edge(from: reverse ? 1 : 0, to: reverse ? 0 : 1) == 0)
            if first == .lookup {
                #expect(checked == [0])
                #expect(input.reads == 1)
            }
            #expect(graph.edge(from: 0, to: 0) == 3)
            #expect(Array(graph.outgoingEdges(of: 0)) == (reverse ? [2, 3] : [0, 3]))
            #expect(Array(copy.incomingEdges(of: 0)) == (reverse ? [0, 3] : [2, 3]))
            #expect(graph.edge(from: reverse ? 1 : 0, to: reverse ? 0 : 1) == 0)
            #expect(input.reads == 2)
        }
        if reverse { exercise(filtered.reversed().memoized(capacity: 1)) } else { exercise(filtered.memoized(capacity: 1)) }
    }

    @MainActor
    @Test func directedFilterCanResumeAfterInterruptedLookup() async throws {
        let input = SinglePass()
        var checked: [Int] = []
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                checked.append(edge)
                if checked.count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return edge != 1
            }.memoized()
        }
        await Task { @MainActor in
            #expect(graph.edge(from: 0, to: 0) == nil)
        }.value
        #expect(checked == [0, 1])
        #expect(graph.edge(from: 0, to: 1) == 0)
        #expect(graph.outgoingEdges(of: 0) == [0, 3])
        #expect(input.reads == 1)
    }
}

extension FilteredInputTests {
    @Test(arguments: FirstRead.allCases, [false, true])
    func directedLookupSharesInnerCacheState(first: FirstRead, reverse: Bool) {
        let input = SinglePass()
        let inner = input.filterEdges { $0 != 1 }.memoized(capacity: 1)
        if first == .lookup { #expect(inner.edge(from: 0, to: 1) == 0) }
        if first == .outgoing { #expect(inner.outgoingEdges(of: 0) == [0, 3]) }
        if first == .incoming { #expect(inner.incomingEdges(of: 0) == [2, 3]) }
        func exercise<G: EdgeLookupGraph & BidirectionalGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            #expect(graph.edge(from: reverse ? 1 : 0, to: reverse ? 0 : 1) == 0)
            #expect(inner.edge(from: 0, to: 1) == 0)
            _ = inner.outDegree(of: 1)
            let row = reverse ? Array(graph.incomingEdges(of: 0)) : Array(graph.outgoingEdges(of: 0))
            #expect(row == [0, 3])
            #expect(input.reads == (first == .incoming ? 3 : 2))
        }
        if reverse { exercise(inner.reversed().memoized()) } else { exercise(inner.memoized()) }
    }
}

extension FilteredInputTests {
    @Test func directedSelectionSharesOnlyVisibleRowsThroughComputedProperties() {
        let input = SinglePass()
        let graph = input.induced(by: [0]).withEdgeProperty(for: Fee.self) { _, _ in
            Issue.record("Lookup does not require the computed property")
            return 0
        }.memoized()
        #expect(graph.edge(from: 0, to: 1) == nil)
        #expect(input.reads == 0)
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(graph.outgoingEdges(of: 0) == [3])
        #expect(graph.incomingEdges(of: 0) == [3])
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @Test func aCompletedScanSettlesAbsentDestinationsWithoutCachingQueries() {
        let input = SinglePass()
        var checked: [Int] = []
        let graph = input.filterEdges { edge in
            checked.append(edge)
            return true
        }.memoized()
        for destination in 2 ..< 20 {
            #expect(graph.edge(from: 0, to: destination) == nil)
        }
        #expect(graph.edge(from: 0, to: 1) == 0)
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(checked == [0, 1, 3])
        #expect(input.reads == 1)
    }

    @Test func aHiddenTargetDoesNotCompleteTheScan() {
        let input = SinglePass()
        let graph = input.filterVertices { $0 != 1 }.memoized()
        #expect(graph.edge(from: 0, to: 1) == nil)
        #expect(input.reads == 0)
        #expect(graph.edge(from: 0, to: 2) == nil)
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(graph.edge(from: 0, to: 1) == nil)
        #expect(input.reads == 1)
    }
}

extension FilteredInputTests {
    @Test(arguments: [false, true])
    func completedRowResumesEndpointChecksInOrder(reverse: Bool) {
        let input = SinglePass()
        var checked: [Int] = []
        let filtered = input.filterEdges { edge in
            checked.append(edge)
            return true
        }
        func exercise<G: EdgeLookupGraph & BidirectionalGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let row = reverse ? Array(graph.incomingEdges(of: 0)) : Array(graph.outgoingEdges(of: 0))
            #expect(row == [0, 1, 3])
            checked.removeAll()
            let copy = graph
            #expect(graph.edge(from: reverse ? 1 : 0, to: reverse ? 0 : 1) == 0)
            #expect(checked == [0])
            #expect(copy.edge(from: 0, to: 0) == 3)
            #expect(checked == [0, 1, 3])
            for target in 1 ... 9 {
                let edge = graph.edge(from: reverse ? target : 0, to: reverse ? 0 : target)
                #expect(edge == (target == 1 ? 0 : nil))
            }
            #expect(checked == [0, 1, 3])
            #expect(input.reads == 1)
        }
        if reverse { exercise(filtered.reversed().memoized(capacity: 1)) } else { exercise(filtered.memoized(capacity: 1)) }
    }

    @MainActor
    @Test func cancelledEndpointCheckRetriesOnlyTheInterruptedCandidate() async throws {
        let input = SinglePass()
        var checked: [Int] = []
        var interrupt = false
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                checked.append(edge)
                if interrupt && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.memoized()
        }
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 3])
        checked.removeAll()
        interrupt = true
        await Task { @MainActor in
            #expect(graph.edge(from: 0, to: 0) == nil)
        }.value
        #expect(checked == [0, 1])
        interrupt = false
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(graph.edge(from: 0, to: 1) == 0)
        #expect(checked == [0, 1, 1, 3])
        #expect(input.reads == 1)
    }
}

extension FilteredInputTests {
    @Test func nestedLookupResumesCheckedEndpointsAfterInnerEviction() {
        let input = SinglePass()
        var checked: [Int] = []
        let inner = input.filterEdges { edge in
            checked.append(edge)
            return true
        }.memoized(capacity: 1)
        #expect(inner.outgoingEdges(of: 0) == [0, 1, 3])
        checked.removeAll()
        #expect(inner.edge(from: 0, to: 1) == 0)
        #expect(checked == [0])
        let outer = inner.reversed().memoized()
        #expect(outer.edge(from: 1, to: 0) == 0)
        #expect(checked == [0])
        _ = inner.outDegree(of: 1)
        checked.removeAll()
        #expect(outer.edge(from: 0, to: 0) == 3)
        #expect(outer.edge(from: 1, to: 0) == 0)
        #expect(checked == [1, 3])
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @Test func nestedEndpointCheckCannotOverwriteALongerPrefix() {
        let input = SinglePass()
        var onCheck: (() -> Void)?
        var checked: [Int] = []
        let graph = input.filterEdges { edge in
            checked.append(edge)
            onCheck?()
            return true
        }.memoized()
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 3])
        checked.removeAll()
        onCheck = {
            onCheck = nil
            #expect(graph.edge(from: 0, to: 0) == 3)
        }
        #expect(graph.edge(from: 0, to: 1) == 0)
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(graph.edge(from: 0, to: 2) == nil)
        #expect(checked == [0, 0, 1, 3])
        #expect(input.reads == 1)
    }
}

extension FilteredInputTests {
    @Test func missingDestinationIndexesTheFirstSortedParallelEdge() {
        let input = SinglePass()
        var checked: [Int] = []
        let graph = input.orderingOutgoingEdges(by: >).filterEdges { edge in
            checked.append(edge)
            return true
        }.memoized()
        #expect(graph.edge(from: 0, to: 2) == nil)
        #expect(graph.edge(from: 0, to: 1) == 1)
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(checked == [3, 1, 0])
        #expect(input.reads == 1)
    }

    @Test func sortedFilterKeepsTheLoopAfterLookup() {
        let input = SinglePass()
        var comparisons = 0
        let graph = input.orderingOutgoingEdges { left, right in
            comparisons += 1
            return left > right
        }.filterEdges { $0 == 3 }.memoized()

        #expect(graph.edge(from: 0, to: 0) == 3)
        let count = comparisons
        #expect(count > 0)
        #expect(graph.outgoingEdges(of: 0) == [3])
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(comparisons == count)
        #expect(input.reads == 1)
    }
}

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true])
    func interruptedDirectedSortRestartsFromTheOriginalRow(filter: Bool) async throws {
        let input = SinglePass()
        var comparisons = 0
        let ordered = try input.withTaskCancellation { base in
            base.orderingOutgoingEdges { left, right in
                comparisons += 1
                if comparisons == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return left > right
            }
        }
        @MainActor
        func exercise<G: EdgeLookupGraph & IncidenceGraph>(_ graph: G) async where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            await Task { @MainActor in
                #expect(graph.edge(from: 0, to: 1) == nil)
            }.value
            #expect(comparisons == 1)
            #expect(graph.edge(from: 0, to: 1) == 1)
            #expect(Array(graph.outgoingEdges(of: 0)) == [3, 1, 0])
            #expect(input.reads == 1)
        }
        if filter { await exercise(ordered.filterEdges { _ in true }.memoized()) } else { await exercise(ordered.memoized()) }
    }
}

extension FilteredInputTests {
    @MainActor
    @Test func cancellingTheFilterBeforeSortingPreservesTheUncheckedSuffix() async throws {
        let input = SinglePass()
        var checked: [Int] = []
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                checked.append(edge)
                if checked.count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return edge != 1
            }.orderingOutgoingEdges(by: >).memoized()
        }
        await Task { @MainActor in
            #expect(graph.edge(from: 0, to: 0) == nil)
        }.value
        #expect(checked == [0, 1])
        #expect(graph.outgoingEdges(of: 0) == [3, 0])
        #expect(graph.edge(from: 0, to: 1) == 0)
        #expect(input.reads == 1)
    }
}

extension FilteredInputTests {
    private final class ArrayInput: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        var reads = 0
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { edge % 2 + 1 }
        func outgoingEdges(of vertex: Int) -> [Int] {
            guard vertex == 0 else { return [] }
            reads += 1
            return reads == 1 ? [2, 1, 0, 3] : []
        }
    }

    @Test func arrayInputIsRetainedWithoutEvaluatingTheSuffix() {
        let input = ArrayInput()
        var checked: [Int] = []
        let graph = input.filterEdges { edge in
            checked.append(edge)
            return true
        }.memoized()
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(checked == [2])
        #expect(graph.edge(from: 0, to: 3) == nil)
        #expect(graph.edge(from: 0, to: 2) == 1)
        #expect(graph.outgoingEdges(of: 0) == [2, 1, 0, 3])
        #expect(input.reads == 1)
    }

    @Test func repeatingOneDestinationDoesNotHashItOrRecheckVisibility() {
        let vertices = (0 ... 3).map { _ in LookupVertex() }
        var visits = 0
        let input = LazyIncidenceGraph { (_: LookupVertex) in [vertices[1], vertices[1], vertices[2]] }
        let graph = input.filterEdges { _ in
            visits += 1
            return true
        }.memoized()
        for _ in 0 ..< 16 {
            #expect(graph.edge(from: vertices[0], to: vertices[1])?.destination === vertices[1])
        }
        #expect(visits == 1)
        #expect(vertices[1].hashes == 0)

        // A second destination can grow the index. A miss completes the row.
        #expect(graph.edge(from: vertices[0], to: vertices[2])?.destination === vertices[2])
        let afterSecond = visits
        #expect(graph.edge(from: vertices[0], to: vertices[1])?.destination === vertices[1])
        #expect(visits == afterSecond)
        #expect(graph.edge(from: vertices[0], to: vertices[3]) == nil)
        #expect(graph.edge(from: vertices[0], to: vertices[1])?.destination === vertices[1])
        #expect(graph.edge(from: vertices[0], to: vertices[2])?.destination === vertices[2])
    }

    @Test func aSuccessfulLookupSkipsHashingUnrequestedDestinations() {
        let vertices = (0 ... 4).map { _ in LookupVertex() }
        let input = LazyIncidenceGraph { (source: LookupVertex) in
            source === vertices[0] ? [vertices[1], vertices[1], vertices[2], vertices[1], vertices[3]] : []
        }
        let graph = input.filterEdges { _ in true }.memoized()
        #expect(graph.edge(from: vertices[0], to: vertices[3])?.destination === vertices[3])
        #expect(vertices[1].hashes == 0)
        #expect(vertices[2].hashes == 0)
        #expect(graph.edge(from: vertices[0], to: vertices[4]) == nil)
        #expect(graph.edge(from: vertices[0], to: vertices[2])?.destination === vertices[2])
    }
}

extension FilteredInputTests {
    private final class LookupVertex: Hashable {
        var hashes = 0
        var onCompare: (() -> Void)?
        var onHash: (() -> Void)?

        static func == (left: LookupVertex, right: LookupVertex) -> Bool {
            left.onCompare?()
            return left === right
        }
        func hash(into hasher: inout Hasher) {
            hashes += 1
            onHash?()
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @Test(arguments: [false, true])
    func listingMissCanInvalidateAndWarmAnotherRow(sorted: Bool) {
        let query = LookupVertex()
        let warm = LookupVertex()
        let replacement = LookupVertex()
        var reads: [LookupVertex] = []
        let selection = LazyIncidenceGraph { (vertex: LookupVertex) in
            reads.append(vertex)
            return [vertex]
        }.induced(by: [query, warm, replacement])

        func check<G: IncidenceGraph & EdgeListGraph>(_ input: G) where G.VertexDescriptor == LookupVertex {
            let graph = input.memoized(capacity: 1)
            #expect(graph.outgoingEdges(of: warm).count == 1)
            query.onHash = {
                query.onHash = nil
                graph.invalidate()
                #expect(graph.outgoingEdges(of: replacement).count == 1)
            }
            #expect(graph.edges().prefix(1).compactMap { graph.source(of: $0) } == [query])
            #expect(query.onHash == nil)
            #expect(graph.outgoingEdges(of: replacement).count == 1)
            #expect(reads == [warm, replacement, query])
        }

        if sorted {
            check(selection.orderingOutgoingEdges { _, _ in false })
        } else {
            check(selection)
        }
    }

    @Test(arguments: [false, true])
    func pairedRowCanInvalidateWhileCheckingTheOppositeDirection(incoming: Bool) {
        struct Loops: BidirectionalGraph {
            typealias VertexDescriptor = LookupVertex
            typealias EdgeDescriptor = LookupVertex
            func incomingEdges(of vertex: LookupVertex) -> [LookupVertex] { [vertex] }
            func outgoingEdges(of vertex: LookupVertex) -> [LookupVertex] { [vertex] }
            func source(of edge: LookupVertex) -> LookupVertex? { edge }
            func destination(of edge: LookupVertex) -> LookupVertex? { edge }
        }

        func read(invalidateAt site: Int?) -> Int {
            let graph = Loops().undirected().filterEdges { _ in true }.memoized()
            let warm = LookupVertex()
            let query = LookupVertex()
            if incoming { _ = graph.outgoingEdges(of: warm) } else { _ = graph.incomingEdges(of: warm) }

            query.onHash = {
                if query.hashes == site { graph.invalidate() }
            }
            let edges = incoming ? graph.incomingEdges(of: query) : graph.outgoingEdges(of: query)
            query.onHash = nil
            #expect(edges.map(\.base) == [query, query])
            return query.hashes
        }

        // Exercise every probe without prescribing the number of hash calls.
        let hashes = read(invalidateAt: nil)
        for site in 0 ..< hashes { _ = read(invalidateAt: site + 1) }
    }

    @Test(arguments: [1, 2, nil] as [Int?], [false, true])
    func invalidatingAPartialRowDuringHashingKeepsTheReplacement(capacity: Int?, traverse: Bool) {
        for hit in [false, true] {
            let source = LookupVertex()
            let other = LookupVertex()
            let initial = hit ? source : LookupVertex()
            var reads: [LookupVertex] = []
            let input = LazyIncidenceGraph { (vertex: LookupVertex) in
                reads.append(vertex)
                return [vertex]
            }.filterEdges { _ in true }
            let graph = capacity.map { input.memoized(capacity: $0) } ?? input.memoized()
            #expect(graph.edge(from: initial, to: initial)?.destination === initial)
            source.onHash = {
                source.onHash = nil
                graph.invalidate()
                #expect(graph.edge(from: other, to: other)?.destination === other)
            }

            if traverse {
                #expect(graph.outDegree(of: source) == 1)
            } else {
                #expect(graph.edge(from: source, to: source)?.destination === source)
            }
            #expect(source.onHash == nil)
            #expect(graph.edge(from: other, to: other)?.destination === other)
            #expect(graph.edge(from: source, to: source)?.destination === source)
            #expect(reads == (hit ? [initial, other, source] : [initial, other, source, source]))
        }
    }

    @Test(arguments: [false, true], [false, true])
    func aRowLookupCanFinishAfterItsKeyReplacesTheCache(duringHash: Bool, invalidate: Bool) {
        let source = LookupVertex()
        let other = LookupVertex()
        var reads: [LookupVertex] = []
        let input = LazyIncidenceGraph { (vertex: LookupVertex) in
            reads.append(vertex)
            return [vertex]
        }
        let graph = input.filterEdges { _ in true }.memoized(capacity: 1)
        #expect(graph.outDegree(of: source) == 1)
        let replace = {
            source.onHash = nil
            source.onCompare = nil
            if invalidate { graph.invalidate() }
            _ = graph.outDegree(of: other)
        }
        if duringHash { source.onHash = replace } else { source.onCompare = replace }

        #expect(graph.edge(from: source, to: source)?.destination === source)
        #expect(graph.outDegree(of: other) == 1)
        #expect(graph.outDegree(of: source) == 1)
        #expect(reads == [source, other, source])
    }

    @Test(arguments: [false, true])
    func aRowReplacedWhileRefreshingRecencyStaysEvicted(invalidate: Bool) {
        let source = LookupVertex()
        let second = LookupVertex()
        let replacement = LookupVertex()
        var reads: [LookupVertex] = []
        let graph = LazyIncidenceGraph { (vertex: LookupVertex) in
            reads.append(vertex)
            return [vertex]
        }.filterEdges { _ in true }.memoized(capacity: 2)
        #expect(graph.outDegree(of: source) == 1)
        #expect(graph.outDegree(of: second) == 1)
        source.hashes = 0
        source.onHash = {
            guard source.hashes == 2 else { return }
            source.onHash = nil
            if invalidate { graph.invalidate() }
            _ = graph.outDegree(of: replacement)
        }

        #expect(graph.edge(from: source, to: source)?.destination === source)
        #expect(graph.outDegree(of: replacement) == 1)
        #expect(graph.outDegree(of: source) == 1)
        #expect(reads == [source, second, replacement, source])
    }

    @Test(arguments: [1, 2], [false, true])
    func aSurvivingRowBecomesMostRecentAfterItsKeyLoadsAnotherRow(hash: Int, full: Bool) {
        let first = LookupVertex()
        let source = LookupVertex()
        let other = LookupVertex()
        // The second hash belongs to the recency index. Give it two
        // vertices, keeping one slot free for the nested miss when needed.
        let spare = !full && hash == 2 ? LookupVertex() : nil
        var reads: [LookupVertex] = []
        let graph = LazyIncidenceGraph { (vertex: LookupVertex) in
            reads.append(vertex)
            return [vertex]
        }.filterEdges { _ in true }.memoized(capacity: spare == nil ? 2 : 3)
        if let spare { #expect(graph.outDegree(of: spare) == 1) }
        if full { #expect(graph.outDegree(of: first) == 1) }
        #expect(graph.outDegree(of: source) == 1)
        source.hashes = 0
        source.onHash = {
            guard source.hashes == hash else { return }
            source.onHash = nil
            _ = graph.outDegree(of: other)
        }

        #expect(graph.edge(from: source, to: source)?.destination === source)
        #expect(source.onHash == nil)
        if let spare { #expect(graph.outDegree(of: spare) == 1) }
        #expect(graph.outDegree(of: first) == 1)
        #expect(graph.outDegree(of: source) == 1)
        let initial = spare.map { [$0] } ?? (full ? [first] : [])
        #expect(reads == initial + [source, other, first])
    }

    @Test(arguments: [1, 2], [false, true])
    func aSurvivingRowSharesEndpointsAcrossNestedReads(hash: Int, sameRow: Bool) {
        final class Input: IncidenceGraph {
            typealias VertexDescriptor = LookupVertex
            typealias EdgeDescriptor = LookupVertex
            var destinations = 0
            func outgoingEdges(of vertex: LookupVertex) -> [LookupVertex] { [vertex] }
            func source(of edge: LookupVertex) -> LookupVertex? { edge }
            func destination(of edge: LookupVertex) -> LookupVertex? {
                destinations += 1
                return edge
            }
        }

        let input = Input()
        let source = LookupVertex()
        let other = LookupVertex()
        let graph = input.orderingOutgoingEdges { _, _ in false }.memoized(capacity: 2)
        if hash == 2 { #expect(graph.outDegree(of: LookupVertex()) == 1) }
        #expect(graph.outDegree(of: source) == 1)
        source.hashes = 0
        source.onHash = {
            guard source.hashes == hash else { return }
            source.onHash = nil
            if sameRow {
                _ = graph.edge(from: source, to: source)
            } else {
                _ = graph.outDegree(of: other)
            }
        }

        #expect(graph.edge(from: source, to: source) === source)
        #expect(source.onHash == nil)
        #expect(graph.edge(from: source, to: source) === source)
        #expect(input.destinations == 1)
    }

    // Once the producer has opened a single row, getting to its first
    // predicate needs no second lookup by source in a per-row dictionary.
    @Test(arguments: [false, true])
    func aLocalCursorDoesNotReindexItsSource(paired: Bool) {
        struct Loop: BidirectionalGraph {
            typealias VertexDescriptor = LookupVertex
            typealias EdgeDescriptor = Int

            let vertex: LookupVertex
            func outgoingEdges(of source: LookupVertex) -> [Int] {
                source.hashes = 0
                return [0]
            }
            func incomingEdges(of vertex: LookupVertex) -> [Int] { [0] }
            func source(of edge: Int) -> LookupVertex? { vertex }
            func destination(of edge: Int) -> LookupVertex? { vertex }
        }

        let source = LookupVertex()
        let input = Loop(vertex: source)
        var first: Int?
        func accept() -> Bool {
            if first == nil { first = source.hashes }
            return true
        }
        if paired {
            let graph = input.undirected().filterEdges { _ in accept() }.memoized()
            #expect(graph.edge(from: source, to: source)?.flipped == false)
            #expect(graph.incomingEdges(of: source).map(\.flipped) == [true, false])
        } else {
            let graph = input.filterEdges { _ in accept() }.memoized()
            #expect(graph.edge(from: source, to: source) == 0)
            #expect(graph.outgoingEdges(of: source) == [0])
        }
        #expect(first == 0)
    }

    @MainActor
    @Test(arguments: [false, true])
    func cancellingCandidateComparisonOrHashStopsIndexing(duringHash: Bool) async throws {
        let vertices = (0 ... 4).map { _ in LookupVertex() }
        let input = LazyIncidenceGraph { (source: LookupVertex) in
            source === vertices[0] ? [vertices[2], vertices[1], vertices[1], vertices[3]] : []
        }
        var checked: [LookupVertex] = []
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                checked.append(edge.destination)
                return true
            }.memoized()
        }
        func cancel() { withUnsafeCurrentTask { $0?.cancel() } }
        if duringHash {
            vertices[1].onHash = cancel
        } else {
            vertices[1].onCompare = cancel
        }
        await Task { @MainActor in
            #expect(graph.edge(from: vertices[0], to: vertices[4]) == nil)
            #expect(Task.isCancelled)
        }.value
        #expect(vertices[1].hashes == (duringHash ? 1 : 0))
        #expect(vertices[3].hashes == 0)
        vertices[1].onHash = nil
        vertices[1].onCompare = nil
        #expect(checked == [vertices[2], vertices[1]])
        checked.removeAll()
        #expect(graph.edge(from: vertices[0], to: vertices[3])?.destination === vertices[3])
        #expect(checked == [vertices[2], vertices[1], vertices[1], vertices[3]])
    }
}

extension FilteredInputTests {
    @Test(arguments: [false, true])
    func nestedLookupSharesEndpointProgressWithTheInnerCache(reverse: Bool) {
        let input = SinglePass()
        var checked: [Int] = []
        let filtered = input.filterEdges { edge in
            checked.append(edge)
            return true
        }
        let inner = filtered.memoized(capacity: 2)
        #expect(inner.outgoingEdges(of: 0) == [0, 1, 3])
        checked.removeAll()
        let match = reverse ? inner.reversed().memoized().edge(from: 1, to: 0) : inner.memoized().edge(from: 0, to: 1)
        #expect(match == 0)
        #expect(checked == [0])
        #expect(inner.edge(from: 0, to: 0) == 3)
        #expect(checked == [0, 1, 3])
        #expect(input.reads == 1)
    }

    @Test(arguments: [false, true])
    func retainedLookupCannotEvictANewerRow(invalidate: Bool) {
        let input = SinglePass()
        let inner = input.filterVertices { _ in true }.memoized(capacity: 1)
        #expect(inner.outgoingEdges(of: 0) == [0, 1, 3])
        let outer = inner.memoized()
        #expect(outer.edge(from: 0, to: 1) == 0)
        if invalidate { inner.invalidate() }
        #expect(inner.outgoingEdges(of: 1) == [2])
        #expect(outer.edge(from: 0, to: 0) == 3)
        #expect(inner.outgoingEdges(of: 1) == [2])
        #expect(input.reads == 2)
    }
}

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [1, 2, nil] as [Int?])
    func invalidatingAnIncomingMissPreventsSavingItsCancelledCursor(capacity: Int?) async throws {
        final class Loops: BidirectionalGraph {
            typealias VertexDescriptor = LookupVertex
            typealias EdgeDescriptor = LookupVertex
            var reads: [LookupVertex] = []

            func outgoingEdges(of vertex: LookupVertex) -> [LookupVertex] { [vertex] }
            func incomingEdges(of vertex: LookupVertex) -> [LookupVertex] {
                reads.append(vertex)
                return [vertex]
            }
            func source(of edge: LookupVertex) -> LookupVertex? { edge }
            func destination(of edge: LookupVertex) -> LookupVertex? { edge }
        }

        let input = Loops()
        var interrupt = true
        let warm = LookupVertex()
        let query = LookupVertex()
        let replacement = LookupVertex()
        let graph = try input.withTaskCancellation { base in
            let filtered = base.filterEdges { edge in
                if interrupt, edge === query { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }
            return capacity.map { filtered.memoized(capacity: $0) } ?? filtered.memoized()
        }

        #expect(graph.incomingEdges(of: warm) == [warm])
        query.onHash = {
            query.onHash = nil
            graph.invalidate()
            #expect(graph.incomingEdges(of: replacement) == [replacement])
        }
        await Task { @MainActor in
            #expect(graph.incomingEdges(of: query).isEmpty)
        }.value
        interrupt = false
        #expect(query.onHash == nil)
        #expect(graph.incomingEdges(of: replacement) == [replacement])
        #expect(input.reads == [warm, replacement, query])
        #expect(graph.incomingEdges(of: query) == [query])
        #expect(input.reads == [warm, replacement, query, query])
    }
}
