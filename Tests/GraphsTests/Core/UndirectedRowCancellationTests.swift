import Testing

@testable import Graphs

@MainActor
struct UndirectedRowCancellationTests {
    @Test func ordinaryRowsIgnoreTaskCancellation() async {
        await Task { @MainActor in
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            _ = graph.addEdge(from: vertex, to: vertex)
            let view = graph.memoized().undirected()
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(view.outgoingEdges(of: vertex).map(\.flipped) == [false, true])
            #expect(view.incomingEdges(of: vertex).map(\.flipped) == [true, false])
        }.value
    }

    @Test(arguments: 0 ... 4)
    func bufferedRowsStopAtEveryPrefix(_ prefix: Int) async throws {
        var graph = AdjacencyList()
        let center = graph.addVertex()
        let leaf = graph.addVertex()
        _ = graph.addEdge(from: center, to: leaf)
        _ = graph.addEdge(from: leaf, to: center)
        _ = graph.addEdge(from: center, to: center)
        let view = try graph.withTaskCancellation { $0 }
        await check(view.memoized(), at: center, prefix: prefix)
        await check(view.undirected().memoized(), at: center, prefix: prefix)
    }

    private func check<G: BidirectionalGraph>(_ base: G, at vertex: G.VertexDescriptor, prefix: Int) async
    where G.EdgeDescriptor: Hashable {
        typealias Row = UndirectedGraphView<G>.OutgoingEdges
        let view = base.undirected()
        for row in [view.outgoingEdges(of: vertex), view.incomingEdges(of: vertex), Row(base: base, vertex: vertex)] {
            let expected = Array(row)
            #expect(expected.count == 4)
            await interrupt(AnyIterator(row.makeIterator()), after: prefix, expected: expected)
            #expect(Array(row) == expected)
        }
        let supplied = Row.Iterator(
            base: base,
            vertex: vertex,
            outIt: base.outgoingEdges(of: vertex).makeIterator(),
            inIt: base.incomingEdges(of: vertex).makeIterator()
        )
        await interrupt(AnyIterator(supplied), after: prefix, expected: Array(view.outgoingEdges(of: vertex)))
    }

    private func interrupt<Edge: Equatable>(_ iterator: AnyIterator<Edge>, after prefix: Int, expected: [Edge]) async {
        for edge in expected.prefix(prefix) {
            #expect(iterator.next() == edge)
        }
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(iterator.next() == nil)
        }.value
        #expect(iterator.next() == nil)
    }
}
