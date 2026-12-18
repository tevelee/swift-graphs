import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func yenResumesAndRestarts() {
        let g = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 3, 1)
            (0, 2, 2)
            (2, 3, 1)
            (0, 3, 4)
        }
        let paths = g.allPaths(from: 0, to: 3, using: .yen(weight: .value))
        let it = paths.makeIterator()
        #expect(it.next()?.vertices == [0, 1, 3])
        #expect(it.next()?.vertices == [0, 2, 3])
        #expect(it.next()?.vertices == [0, 3])
        #expect(it.next() == nil)
        #expect(it.next() == nil)
        #expect(paths.map(\.vertices) == [[0, 1, 3], [0, 2, 3], [0, 3]])
        #expect(Array(paths.prefix(2)).map(\.edges) == g.kShortestPaths(from: 0, to: 3, k: 2, using: .yen(weight: .value)).map(\.edges))
        #expect(Array(g.allPaths(from: 3, to: 0, using: .yen(weight: .value))).isEmpty)
    }

    @Test func reconstructTiesIncrementally() {
        let g = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 2, 1)
            (1, 2, 0)
            (2, 1, 0)
            (1, 3, 1)
            (2, 3, 1)
        }
        let saved = g.shortestPaths(from: 0, using: .dijkstra(weight: .value).recordingAllPredecessors())
        let routes = saved.paths(to: 3, in: g)
        #expect(Set(routes.map(\.vertices)) == [[0, 1, 3], [0, 2, 3], [0, 1, 2, 3], [0, 2, 1, 3]])
        #expect(routes.map(\.vertices) == saved.allPaths(to: 3, in: g).map(\.vertices))
        #expect(saved.paths(to: 0, in: g).map(\.vertices) == [[0]])
        #expect(Array(saved.paths(to: 9, in: g)).isEmpty)
        let direct = g.shortestPathSequence(from: 0, to: 3, using: .dijkstra(weight: .value).recordingAllPredecessors())
        #expect(Set(direct.map(\.vertices)) == Set(routes.map(\.vertices)))
        #expect(g.shortestPathSequence(from: 0, to: 3, using: .bfs().recordingAllPredecessors()).map(\.vertices) == [[0, 1, 3], [0, 2, 3]])
    }

    @Test func yenSeparatesPointQueriesFromAlternatives() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 0, 0)
            (0, 1, 0)
            (1, 0, 0)
        }
        let yen = Yen<WeightedGraph<Int, UInt>, UInt>(weight: .value)
        var found: [[Int]] = []
        let observed = yen.observing { event in
            switch event {
                case .pathFound(let path): found.append(path.vertices)
                case .candidateAdded, .pathSelected: Issue.record("Unexpected alternative")
            }
        }

        #expect(graph.shortestPath(from: 0, to: 0, using: yen)?.vertices == [0])
        #expect(graph.shortestPath(from: 0, to: 0, using: observed)?.edges.isEmpty == true)
        #expect(graph.kShortestPaths(from: 0, to: 0, k: 1, using: observed).isEmpty)
        #expect(Array(graph.allPaths(from: 0, to: 0, using: observed)).isEmpty)
        #expect(found == [[0]])
    }

    @Test func cancelledYenQuerySkipsEvenTheZeroEdgePath() async {
        await Task {
            let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
            _ = try? graph.withTaskCancellation { view in
                let yen = Yen<CancellableGraphView<WeightedGraph<Int, UInt>>, UInt>(weight: .uniform(1))
                let observed = yen.observing { _ in Issue.record("Unexpected route after cancellation") }
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(view.shortestPath(from: 0, to: 0, using: observed) == nil)
            }
        }.value
    }

    @Test func rankedPathEventsStopWithTheConsumer() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (0, 2, 3)
        }
        var found = 0
        var candidates = 0
        let ranked = graph.allPaths(from: 0, to: 2, using: .yen(weight: .value)).observing { event in
            switch event {
                case .pathFound: found += 1
                case .candidateAdded: candidates += 1
                case .pathSelected: found += 1
            }
        }
        let it = ranked.makeIterator()
        #expect(found == 0)
        #expect(it.next()?.vertices == [0, 1, 2])
        #expect(found == 1 && candidates == 0)
        #expect(it.next()?.vertices == [0, 2])
        #expect(found == 2 && candidates == 1)
        #expect(Array(graph.allPaths(from: 0, to: 0, using: .yen(weight: .value))).isEmpty)
    }

    @Test func tiedPathsForwardOnlyRequestedReconstructions() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 2, 2)
            (1, 2, 1)
        }
        var events: [String] = []
        let strategy = DijkstraSearch<WeightedGraph<Int, UInt>, UInt>(weight: .value).recordingAllPredecessors()
        let paths = graph.shortestPathSequence(
            from: 0,
            to: 2,
            using: strategy.observing {
                if case .pathFound = $0 { events.append("strategy") }
            }
        ).observing { if case .pathFound = $0 { events.append("sequence") } }
        let it = paths.makeIterator()
        #expect(events.isEmpty)
        #expect(it.next() != nil)
        #expect(events == ["strategy", "sequence"])
        #expect(it.next() != nil)
        #expect(events == ["strategy", "sequence", "strategy", "sequence"])
        let limited = DijkstraSearch<WeightedGraph<Int, UInt>, UInt>(weight: .value).stoppingAfterExpanding(1)
        #expect(Array(graph.shortestPathSequence(from: 0, to: 2, using: limited.recordingAllPredecessors())).isEmpty)
    }
#endif

@Test func twoRoutesOutOfBillions() {
    let g = InlineGraph(vertices: Array(0 ... 99)) { v -> [Int] in
        if v == 99 { return [] }
        return v % 3 == 0 ? [v + 1, v + 2] : [v + 3 - v % 3]
    }
    let saved = g.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
    let firstTwo = Array(saved.paths(to: 99, in: g).prefix(2))
    #expect(firstTwo.count == 2)
    #expect(firstTwo[0].vertices != firstTwo[1].vertices)
    #expect(firstTwo.allSatisfy { $0.edges.count == 66 })
}

@Test func savedRoutesKeepIndependentBacktrackingStacks() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (3, 5), (4, 6), (5, 6)])
    let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
    let routes = saved.paths(to: 6, in: graph)
    let first = routes.makeIterator()
    let second = routes.makeIterator()
    #expect(first.next()?.vertices == [0, 1, 3, 4, 6])
    #expect(first.next()?.vertices == [0, 2, 3, 4, 6])
    #expect(second.next()?.vertices == [0, 1, 3, 4, 6])
    let all = saved.allPaths(to: 6, in: graph).map(\.vertices)
    #expect(all.count == 4)
    #expect(first.map(\.vertices) == Array(all.dropFirst(2)))
    #expect(second.map(\.vertices) == Array(all.dropFirst()))
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func rankedPathObserversComposeInAttachmentOrder() {
        let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
        var events: [String] = []
        let strategy = Yen<WeightedGraph<Int, UInt>, UInt>(weight: .value)
            .observing { _ in events.append("strategy") }
        let paths = graph.allPaths(from: 0, to: 1, using: strategy)
            .observing { _ in events.append("sequence") }
        #expect(events.isEmpty)
        #expect(Array(paths.prefix(1)).count == 1)
        #expect(events == ["strategy", "sequence"])
    }
#endif
