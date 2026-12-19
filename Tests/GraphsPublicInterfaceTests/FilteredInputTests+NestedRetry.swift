import Graphs
import Testing

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true], [false, true])
    func interruptedRowOutlivesInnerEviction(reverse: Bool, warmLookup: Bool) async throws {
        let input = SinglePass()
        var interrupt = false
        let inner = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                if interrupt && edge == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.memoized(capacity: 1)
        }
        @MainActor func exercise<G: BidirectionalGraph & EdgeLookupGraph>(_ graph: G) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let outer = graph.memoized(capacity: 2)
            func row() -> [Int] {
                reverse ? outer.outgoingEdges(of: 0) : outer.incomingEdges(of: 0)
            }
            if warmLookup { #expect(outer.edge(from: reverse ? 1 : 0, to: reverse ? 0 : 1) == 0) }
            interrupt = true
            await Task { @MainActor in
                #expect(row().isEmpty)
                #expect(Task.isCancelled)
            }.value
            interrupt = false
            #expect(inner.outgoingEdges(of: 1) == [2])
            #expect(row() == [2, 3])
            #expect(inner.incomingEdges(of: 0) == [2, 3])
            #expect((reverse ? outer.incomingEdges(of: 0) : outer.outgoingEdges(of: 0)) == [0, 1, 3])
            #expect(input.reads == 3)
        }
        if reverse { await exercise(inner.reversed()) } else { await exercise(inner) }
    }
}

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true])
    func aCheckedOuterReadLeavesTheInputForEitherCache(evict: Bool) async throws {
        let input = SinglePass()
        var checked: [Int] = []
        var interrupt = true
        let inner = input.filterEdges { edge in
            checked.append(edge)
            if interrupt && edge == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }.memoized(capacity: 1)
        let outer = try inner.withTaskCancellation { $0.memoized() }
        await Task { @MainActor in
            #expect(outer.incomingEdges(of: 0).isEmpty)
            #expect(Task.isCancelled)
        }.value
        #expect(checked == [2])
        interrupt = false
        if evict {
            #expect(inner.outgoingEdges(of: 1) == [2])
        } else {
            #expect(inner.incomingEdges(of: 0) == [2, 3])
        }
        checked.removeAll()
        #expect(outer.incomingEdges(of: 0) == [2, 3])
        #expect(checked == (evict ? [2, 3] : []))
        #expect(inner.incomingEdges(of: 0) == [2, 3])
        #expect(input.reads == (evict ? 2 : 1))
    }
}

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true])
    func aSelectionCanResumeEitherRowAfterInnerEviction(incoming: Bool) async throws {
        let input = SinglePass()
        var interrupt = true
        var calls: [Int] = []
        let inner = input.filterEdges { edge in
            calls.append(edge)
            if interrupt && edge == (incoming ? 2 : 1) { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }.memoized(capacity: 1)
        let outer = try inner.withTaskCancellation { $0.induced(by: 0 ... 1).memoized() }
        func row() -> [Int] { incoming ? outer.incomingEdges(of: 0) : outer.outgoingEdges(of: 0) }
        await Task { @MainActor in
            #expect(row().isEmpty)
            #expect(Task.isCancelled)
        }.value
        #expect(calls == (incoming ? [2] : [0, 1]))
        interrupt = false
        #expect(inner.outgoingEdges(of: 1) == [2])
        let expected = incoming ? [2, 3] : [0, 1, 3]
        #expect(row() == expected)
        calls.removeAll()
        #expect((incoming ? inner.incomingEdges(of: 0) : inner.outgoingEdges(of: 0)) == expected)
        #expect(calls.isEmpty)
        #expect(input.reads == 2)
    }
}
