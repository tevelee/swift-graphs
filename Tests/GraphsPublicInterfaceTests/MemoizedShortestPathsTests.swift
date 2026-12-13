import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct MemoizedShortestPathsTests {
        @Test func searchesOncePerSourceAndInvalidatesSelectively() {
            let graph = InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1), (1, 2), (3, 3)])
            var settled: [Int] = []
            let routes = graph.memoizedShortestPaths(
                using: .dijkstra(weight: .uniform(UInt(1))).observing(.vertexExamined) { settled.append($0) }
            )
            #expect(routes.distance(from: 0, to: 1) == .finite(1))
            #expect(routes.path(from: 0, to: 2)?.edges.count == 2)
            #expect(routes.path(from: 0, to: 0)?.edges.isEmpty == true)
            #expect(routes.distance(from: 0, to: 3) == .infinite)
            #expect(routes.distance(from: 0, to: 4) == nil)
            #expect(routes.path(from: 0, to: 3) == nil)
            #expect(routes.shortestPaths(from: 1).source == 1)
            #expect(settled == [0, 1, 2, 1, 2])
            settled.removeAll()
            routes.invalidate(from: 1)
            #expect(routes.distance(from: 1, to: 2) == .finite(1))
            #expect(routes.distance(from: 0, to: 2) == .finite(2))
            #expect(settled == [1, 2])
        }

        @Test func invalidationRefreshesDistancesAndParallelEdges() throws {
            var graph = KeyedGraph<String, Void, UInt>()
            graph["A"] = ()
            graph["B"] = ()
            let first = graph.addEdge(from: "A", to: "B", value: 1)
            let second = graph.addEdge(from: "A", to: "B", value: 2)
            let cheap = try #require(first)
            let alternative = try #require(second)
            var changed = false
            let routes = graph.memoizedShortestPaths(using: .dijkstra(weight: .value { changed && $0 == 1 ? 9 : $0 }))
            #expect(routes.path(from: "A", to: "B")?.edges == [cheap])
            changed = true
            #expect(routes.path(from: "A", to: "B")?.edges == [cheap])
            routes.invalidate()
            #expect(routes.path(from: "A", to: "B")?.edges == [alternative])
            #expect(routes.distance(from: "A", to: "B") == .finite(2))
        }

        @Test func repeatedPathsSkipPredecessorTraversal() {
            var reads = 0
            let graph = InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1), (1, 2)]).filterEdges { _ in
                reads += 1
                return true
            }
            let routes = graph.memoizedShortestPaths(using: .dijkstra(weight: .uniform(UInt(1))))
            _ = routes.shortestPaths(from: 0)
            reads = 0
            #expect(routes.path(from: 0, to: 2)?.edges.count == 2)
            #expect(reads > 0)
            reads = 0
            #expect(routes.path(from: 0, to: 2)?.edges.count == 2)
            #expect(reads == 0)
        }

        @Test func interruptedSearchIsNeverReused() async {
            let searches = await Task {
                let base = InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1)])
                var starts = 0
                _ = try? base.withTaskCancellation { graph in
                    let routes = graph.memoizedShortestPaths(
                        using: .dijkstra(weight: .uniform(UInt(1))).observing(.vertexExamined) { _ in
                            starts += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                    _ = routes.shortestPaths(from: 0)
                    _ = routes.shortestPaths(from: 0)
                }
                return starts
            }.value
            #expect(searches == 2)
        }

        @Test func negativeCyclesRemainVisible() {
            let graph = InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1), (1, 0)])
            let routes = graph.memoizedShortestPaths(using: .bellmanFord(weight: .uniform(-1)))
            #expect(routes.shortestPaths(from: 0).hasNegativeCycle)
            #expect(routes.path(from: 0, to: 1) == nil)
        }
    }
#endif
