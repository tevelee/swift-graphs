import Graphs
import Testing

struct RowExhaustionTests {
    enum Stop: CaseIterable {
        case beforeOpening, betweenRows, duringRow
    }

    @MainActor
    @Test(arguments: Stop.allCases, [false, true])
    func interruptedRowsStayFinished(_ stop: Stop, savingPaths: Bool) async throws {
        let input = InlineGraph(edges: [(0, 1), (1, 2)])
        let graph = try input.withTaskCancellation { $0 }
        var interrupt = false
        var examined: [Int] = []
        let strategy = BreadthFirstSearch<CancellableGraphView<InlineGraph<Int, SimpleEdge<Int>>>>().observing(.vertexExamined) { vertex in
            examined.append(vertex)
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
        }

        func check<S: Sequence>(_ rows: S) async {
            var iterator = rows.makeIterator()
            if stop != .beforeOpening { #expect(iterator.next() != nil) }
            await Task { @MainActor in
                interrupt = stop == .duringRow
                if !interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                #expect(iterator.next() == nil)
                #expect(Task.isCancelled)
                interrupt = false
            }.value

            let before = examined
            #expect(iterator.next() == nil)
            #expect(examined == before)
            #expect(Array(rows).count == 3)
        }

        if savingPaths {
            await check(graph.lazy.shortestPathsForAllPairs(repeating: strategy))
        } else {
            await check(graph.lazy.shortestDistancesForAllPairs(repeating: strategy))
        }
    }

    @MainActor
    @Test(arguments: [false, true])
    func interruptedTiesStayFinished(saved: Bool) async throws {
        let input = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
        let graph = try input.withTaskCancellation { $0 }
        let paths: AnySequence<GraphPath<Int, SimpleEdge<Int>>>
        if saved {
            let result = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            paths = result.paths(to: 3, in: graph)
        } else {
            paths = AnySequence(graph.lazy.allShortestPaths(from: 0, to: 3, using: .bfs().recordingAllPredecessors()))
        }
        let iterator = paths.makeIterator()
        #expect(iterator.next() != nil)
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(iterator.next() == nil)
        }.value
        #expect(iterator.next() == nil)
        #expect(Set(paths.map(\.vertices)) == [[0, 1, 3], [0, 2, 3]])
    }
}
