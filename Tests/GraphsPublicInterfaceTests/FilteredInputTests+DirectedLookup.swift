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
