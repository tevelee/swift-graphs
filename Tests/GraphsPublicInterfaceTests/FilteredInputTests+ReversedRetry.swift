import Graphs
import Testing

extension FilteredInputTests {
    enum InterruptedRead: CaseIterable, Sendable {
        case incoming, outgoing, lookup
    }

    @MainActor
    @Test(arguments: InterruptedRead.allCases)
    func interruptedReversedSortKeepsBothInputs(_ read: InterruptedRead) async throws {
        let input = SinglePass()
        var interrupt = true
        var comparisons = 0
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                if interrupt && edge == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.reversed().orderingOutgoingEdges {
                comparisons += 1
                return $0 > $1
            }.memoized(capacity: 1)
        }
        await Task { @MainActor in
            if read == .incoming {
                #expect(graph.incomingEdges(of: 0).isEmpty)
            } else if read == .lookup {
                #expect(graph.edge(from: 0, to: 1) == nil)
            } else {
                #expect(graph.outgoingEdges(of: 0).isEmpty)
            }
            #expect(Task.isCancelled)
        }.value
        #expect(comparisons == 0)
        interrupt = false
        #expect(graph.incomingEdges(of: 0) == [0, 1, 3])
        #expect(comparisons == 0)
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(graph.outgoingEdges(of: 0) == [3, 2])
        #expect(input.reads == 2)
    }

    @MainActor
    @Test(arguments: [false, true])
    func retryIncomingAfterOrderingBothDirections(cancelDuringSort: Bool) async throws {
        let input = SinglePass()
        var interrupt = true
        var outerComparisons = 0
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                if interrupt && !cancelDuringSort && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.orderingOutgoingEdges {
                if interrupt && cancelDuringSort { withUnsafeCurrentTask { $0?.cancel() } }
                return $0 > $1
            }.reversed().orderingOutgoingEdges {
                outerComparisons += 1
                return $0 < $1
            }.memoized(capacity: 1)
        }
        await Task { @MainActor in
            #expect(graph.incomingEdges(of: 0).isEmpty)
            #expect(Task.isCancelled)
        }.value
        interrupt = false
        #expect(graph.incomingEdges(of: 0) == [3, 1, 0])
        #expect(outerComparisons == 0)
        #expect(graph.outgoingEdges(of: 0) == [2, 3])
        #expect(input.reads == 2)
    }
}
