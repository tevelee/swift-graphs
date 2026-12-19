import Testing

@testable import Graphs

struct RowReplayOperationCountTests {
    @Test(arguments: [1, 8, 128])
    func snapshotRowsShareTheirExistingStorage(size: Int) throws {
        let graph = GraphFamily.parallel.make(size: size).graph.snapshot()
        let rows = SearchRows<IncidenceSnapshot<Int, Int>>([])
        let original = graph.outgoingEdges(of: 0)
        let retained = rows.prefix(graph, 0)
        #expect(retained.element(at: 0) == 0)
        #expect(rows.prefix(graph, 0) === retained)
        try #require(retained.values.count == size)
        let shared = original.withUnsafeBufferPointer { source in
            retained.values.withUnsafeBufferPointer { $0.baseAddress == source.baseAddress }
        }
        #expect(shared)
        #expect(retained.element(at: size - 1) == size - 1)
        #expect(retained.element(at: size) == nil)
    }

    @Test func aStreamReadsOnlyTheRequestedPrefix() {
        let graph = GraphFamily.parallel.make(size: 8).graph
        let rows = SearchRows<CountedGraph>([])
        let first = rows.prefix(graph, 0)
        #expect(graph.sequences.first?.pulls == 0)
        #expect(first.element(at: 0) == 0)
        let second = rows.prefix(graph, 0)
        #expect(second.element(at: 0) == 0)
        #expect(graph.sequences.first?.pulls == 1)
        #expect(second.element(at: 1) == 1)
        #expect(first.element(at: 1) == 1)
        #expect(graph.sequences.first?.pulls == 2)
        #expect(graph.rows == [0])
    }
}
