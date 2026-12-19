import Graphs
import Testing

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true], [false, true])
    func interruptedIncomingFilterKeepsItsOwnInput(reverse: Bool, warmLookup: Bool) async throws {
        let input = SinglePass()
        var interrupt = true
        let filtered = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                if interrupt && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.induced(by: [0, 1])
        }
        @MainActor func exercise<G: BidirectionalGraph & EdgeLookupGraph>(_ graph: G) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            func query() -> Int? { graph.edge(from: reverse ? 0 : 1, to: reverse ? 1 : 0) }
            func row() -> [Int] {
                reverse ? Array(graph.outgoingEdges(of: 1)) : Array(graph.incomingEdges(of: 1))
            }
            if warmLookup { #expect(query() == 2) }
            await Task { @MainActor in
                #expect(row().isEmpty)
                #expect(Task.isCancelled)
            }.value
            interrupt = false
            #expect(query() == 2)
            #expect(row() == [0, 1])
            #expect(row() == [0, 1])
            #expect(input.reads == 2)
        }
        if reverse {
            await exercise(filtered.reversed().memoized(capacity: 1))
        } else {
            await exercise(filtered.memoized(capacity: 1))
        }
    }
}

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true])
    func orderingOutgoingEdgesKeepsInterruptedIncomingOrder(sortFirst: Bool) async throws {
        let input = SinglePass()
        var interrupt = true
        let filtered = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                if interrupt && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }
        }
        @MainActor func exercise<G: BidirectionalGraph>(_ graph: G) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            await Task { @MainActor in
                #expect(Array(graph.incomingEdges(of: 1)).isEmpty)
                #expect(Task.isCancelled)
            }.value
            interrupt = false
            #expect(Array(graph.incomingEdges(of: 1)) == [0, 1])
            #expect(input.reads == 1)
        }
        if sortFirst {
            await exercise(filtered.orderingOutgoingEdges(by: >).induced(by: [0, 1]).memoized())
        } else {
            await exercise(filtered.induced(by: [0, 1]).orderingOutgoingEdges(by: >).memoized())
        }
    }
}
