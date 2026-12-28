#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    import Graphs
    import Testing

    struct GridSequenceSharingTests {
        @Test func workersResumeAtTheCopiedPosition() async {
            let grid = GridGraph(width: 4, height: 3, allowedDirections: [.right, .up, .downLeft])
            let middle = GridGraph.Vertex(x: 1, y: 1)
            await check(grid.vertices())
            await check(grid.edges())
            await check(grid.outgoingEdges(of: middle))
            await check(grid.incomingEdges(of: middle))
        }

        private func check<S: Sequence & Sendable>(_ row: S) async where S.Iterator: Sendable, S.Element: Equatable & Sendable {
            var iterator = row.makeIterator()
            let first = iterator.next()
            let saved = iterator
            let worker = Task.detached { Array(IteratorSequence(saved)) }
            let restarted = Task.detached { Array(row) }
            let rest = Array(IteratorSequence(iterator))
            let expected = Array(row)
            #expect(first == expected.first)
            #expect(rest == Array(expected.dropFirst()))
            #expect(await worker.value == rest)
            #expect(await restarted.value == expected)
        }
    }
#endif
