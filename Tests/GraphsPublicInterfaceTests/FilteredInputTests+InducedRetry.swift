import Graphs
import Testing

extension FilteredInputTests {
    @MainActor
    @Test(arguments: [false, true], [false, true])
    func interruptedFilterUnderSelectionKeepsTheOriginalInput(lookup: Bool, cancelOutside: Bool) async throws {
        let input = SinglePass()
        var checked: [Int] = []
        var interrupt = true
        func keep(_ edge: Int) -> Bool {
            checked.append(edge)
            if interrupt && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            return edge != 1
        }
        @MainActor func exercise<G: IncidenceGraph & EdgeLookupGraph>(_ graph: G) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            await Task { @MainActor in
                if lookup {
                    #expect(graph.edge(from: 0, to: 0) == nil)
                } else {
                    #expect(Array(graph.outgoingEdges(of: 0)).isEmpty)
                }
            }.value
            #expect(checked.last == 1)
            interrupt = false
            #expect(Array(graph.outgoingEdges(of: 0)) == [0, 3])
            #expect(graph.edge(from: 0, to: 1) == 0)
            #expect(input.reads == 1)
        }
        if cancelOutside {
            let graph = try input.filterEdges(where: keep).withTaskCancellation { $0.induced(by: [0, 1]).memoized(capacity: 1) }
            await exercise(graph)
        } else {
            let graph = try input.withTaskCancellation { $0.filterEdges(where: keep).induced(by: [0, 1]).memoized(capacity: 1) }
            await exercise(graph)
        }
    }
}

extension FilteredInputTests {
    @MainActor
    @Test func aSuccessfulLookupLeavesTheNextFilteredEdgeForRetry() async throws {
        let input = SinglePass()
        var checked: [Int] = []
        var interrupt = true
        let graph = try input.withTaskCancellation { base in
            base.filterEdges { edge in
                checked.append(edge)
                if interrupt && edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.induced(by: [0, 1]).retainingEdges([0, 1, 3]).memoized(capacity: 1)
        }
        #expect(graph.edge(from: 0, to: 1) == 0)
        #expect(!checked.isEmpty && checked.allSatisfy { $0 == 0 })
        await Task { @MainActor in
            #expect(graph.outgoingEdges(of: 0).isEmpty)
        }.value
        #expect(checked.last == 1)
        interrupt = false
        #expect(graph.outgoingEdges(of: 0) == [0, 1, 3])
        #expect(input.reads == 1)
        #expect(graph.incomingEdges(of: 0) == [3])
        #expect(input.reads == 2)
    }
}
