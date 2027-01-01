import Graphs
import Testing

struct SavedRowCompletionTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func negativeCycleInvalidatesOnlyReachableRowsAndEveryTable() {
            let graph = WeightedGraph<Int, Int>(edges: [(2, 3, 5), (0, 1, -2), (1, 0, 1)])
            let row = graph.shortestPaths(from: 0, using: .bellmanFord())
            #expect(row.status == .negativeCycle)
            #expect(row.distance(to: 1) == nil)
            #expect(row.distanceMap[1] == nil)
            #expect(row.predecessorMap[1] == nil)
            #expect(row.unbound.status == .negativeCycle)
            #expect(row.unbound.distance(to: 1) == nil)
            #expect(graph.shortestPaths(from: 2, using: .bellmanFord()).status == .complete)
            let tables = [
                graph.shortestPathsForAllPairs(weight: .value),
                graph.shortestPathsForAllPairs(using: .johnson()),
                graph.shortestPathsForAllPairs(repeating: .bellmanFord()),
            ]
            for table in tables {
                #expect(table.status == .negativeCycle)
                #expect(table.distance(from: 0, to: 1) == nil)
                #expect(table.shortestPaths(from: 2) == nil)
                #expect(table.predecessors.isEmpty && table.distances.isEmpty)
            }
        }

        @Test func emptyAndZeroCostGraphsSucceed() {
            let empty = WeightedGraph<Int, Int>()
            #expect(empty.shortestPathsForAllPairs(weight: .value).status == .complete)
            #expect(empty.shortestPathsForAllPairs(using: .johnson()).status == .complete)
            #expect(empty.shortestPathsForAllPairs(repeating: .bellmanFord()).status == .complete)
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, -2), (1, 0, 2)])
            let table = graph.shortestPathsForAllPairs(weight: .value)
            #expect(table.status == .complete)
            #expect(table.shortestPaths(from: 0)?.status == .complete)
            #expect(table.shortestPaths(from: 2) == nil)
            let cycle = WeightedGraph<Int, Double>(edges: [(0, 1, -2), (1, 0, 1)])
            #expect(cycle.shortestPathsForAllPairs(weight: .value).status == .negativeCycle)
        }
    #endif

    @Test func breadthFirstCompletionRequiresEveryQueuedExpansion() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 3)])
        let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>()
        let capped = bfs.stoppingAfterExpanding(2).observing(.vertexExamined) { _ in }
        let row = graph.shortestPaths(from: 0, using: capped)
        #expect(!row.isComplete)
        #expect(row.distance(to: 2) == .infinite)
        #expect(row.distance(to: 3) == .infinite)
        #expect(!row.unbound.isComplete)
        #expect(row.unbound.status == .incomplete)
        #expect(row.source == 0)
        #expect(row.status == .incomplete)
        #expect(row.distance(to: 1) == .finite(1))
        #expect(graph.shortestPathsForAllPairs(repeating: capped).status == .incomplete)
        #expect(row.path(to: 1)?.vertices == [0, 1])
        #expect(row.tree() == nil)
        #expect(graph.shortestPathsForAllPairs(repeating: capped).distances.isEmpty)
        #expect(graph.lazy.shortestPathsForAllPairs(repeating: capped).first { $0.source == 0 }?.isComplete == false)
        #expect(graph.shortestPaths(from: 0, using: bfs.stoppingAfterExpanding(3)).isComplete)
        #expect(graph.shortestPaths(from: 3, using: bfs.stoppingAfterExpanding(1)).isComplete)
        #expect(!graph.shortestPaths(from: 3, using: bfs.stoppingAfterExpanding(0)).isComplete)
        #expect(graph.shortestPaths(from: 0, using: bfs.withinHops(1)).isComplete)
    }

    @Test func drainingDiscoveriesAfterALimitDoesNotCertifyCompletion() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>()
        let row = graph.shortestPaths(from: 0, using: bfs.stoppingAfterDiscovering(2))
        #expect(!row.isComplete)
        #expect(row.distance(to: 1) == .finite(1))
        #expect(graph.shortestPaths(from: 0, using: bfs.stoppingAfterDiscovering(4)).isComplete)
        #expect(!graph.shortestPaths(from: 0, using: bfs.stoppingAfterDiscovering(0)).isComplete)
    }

    @Test func cancelledRowRemainsIncompleteEvenAtTheLastVertex() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            _ = try? graph.withTaskCancellation { view in
                let paths = view.shortestPaths(
                    from: 0,
                    using: .bfs().observing(.vertexExamined) { vertex in
                        if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                )
                #expect(!paths.isComplete)
                #expect(paths.distance(to: 0) == nil)
                #expect(paths.unbound.distance(to: 0) == .finite(0))
            }
            #expect(Task.isCancelled)
            #expect(graph.shortestPaths(from: 0, using: .bfs()).isComplete)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test(arguments: [-1, Int.min])
        func denseNegativeCyclesStopBeforeWrapCountsOverflow(weight: Int) {
            var edges: [(Int, Int, Int)] = []
            for source in 0 ..< 81 {
                for destination in 0 ..< 81 {
                    edges.append((source, destination, weight))
                }
            }
            let graph = WeightedGraph<Int, Int>(edges: edges)
            let result = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value))
            #expect(result.status == .negativeCycle)
            #expect(result.distances.isEmpty)
        }

        @Test func staleHeapEntriesDoNotMakeAnExhaustedSearchIncomplete() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 2, 8)
                (0, 1, 1)
                (1, 2, 1)
            }
            let strategy = Dijkstra<WeightedGraph<Int, UInt>, UInt>(weight: .value)
            for budget in 0 ... 4 {
                let limited = strategy.stoppingAfterExpanding(budget)
                for row in [graph.shortestPaths(from: 0, using: limited), graph.shortestPaths(from: 0, using: limited.skippingSettledDestinations())] {
                    #expect(row.isComplete == (budget >= 3))
                    #expect(row.distance(to: 2) == (budget >= 3 ? .finite(2) : .infinite))
                    #expect(row.predecessors.keys.contains(2) == (budget >= 3))
                    if budget >= 2 { #expect(row.path(to: 1)?.vertices == [0, 1]) }
                }
            }
        }

        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }
        }

        @Test(arguments: [true, false])
        func dijkstraSavesEachCostBeforeFinishingItsVertex(cancelDuringSave: Bool) async throws {
            try await Task {
                let start = Vertex()
                let end = Vertex()
                let graph = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(start, end)])
                let view = try graph.withTaskCancellation { $0 }
                var finished: [Vertex] = []
                let row = view.shortestPaths(
                    from: start,
                    using: .dijkstra(weight: .unit).observing { event in
                        guard case .vertexFinished(let vertex) = event else { return }
                        finished.append(vertex)
                        // Arm before the last cost is saved, or after all work should be done.
                        if vertex === (cancelDuringSave ? start : end) {
                            end.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                )
                end.onHash = nil
                #expect(Task.isCancelled == cancelDuringSave)
                #expect(row.isComplete == !cancelDuringSave)
                #expect(finished == (cancelDuringSave ? [start] : [start, end]))
                #expect(row.distance(to: end) == (cancelDuringSave ? nil : .finite(1)))
                #expect(row.unbound.distance(to: end) == .finite(1))
                #expect(row.unbound.path(to: end, in: graph)?.vertices == [start, end])
            }.value
        }

        @Test func cancellingDijkstraDiscardsPendingLabels() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2)])
                _ = try? graph.withTaskCancellation { view in
                    let row = view.shortestPaths(
                        from: 0,
                        using: .dijkstra(weight: .unit).observing(.edgeRelaxed) { _ in
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                    #expect(!row.isComplete)
                    #expect(row.distance(to: 0) == nil)
                    #expect(row.unbound.distance(to: 0) == .finite(0))
                    #expect(row.unbound.distance(to: 1) == .infinite)
                    #expect(!row.predecessors.keys.contains(1))
                }
                #expect(Task.isCancelled)
            }.value
        }
    #endif
}
