import Graphs
import Testing

struct ShortestPathStrategyTests {
    @Test func bfsGoalDistanceRespectsPoliciesAndObservations() {
        let graph = InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1), (0, 2), (1, 2), (3, 3)])
        #expect(graph.shortestDistance(from: 0, to: 0, using: .bfs()) == 0)
        #expect(graph.shortestDistance(from: 0, to: 2, using: .bfs()) == 1)
        #expect(graph.shortestDistance(from: 0, until: { $0 == 3 }, using: .bfs()) == nil)
        let detour = graph.shortestDistance(from: 0, until: { $0 == 2 }, using: .bfs().allowingTraversal { $0 != 0 || $1 != 2 })
        #expect(detour == 2)
        var seen: [Int] = []
        let observed = graph.shortestDistance(
            from: 0,
            to: 2,
            using: .bfs().allowingTraversal { $0.from != 0 || $0.to != 2 }.observing(.vertexExamined) { seen.append($0) }
        )
        #expect(observed == detour)
        #expect(seen == [0, 1, 2])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func savedDijkstraReplacesQueuedPredecessorsAndSkipsStaleEntries() {
            var graph = KeyedGraph<Int, Void, UInt>()
            for vertex in 0 ... 3 { graph[vertex] = () }
            graph.addEdge(from: 0, to: 2, value: 9)
            graph.addEdge(from: 0, to: 1, value: 1)
            graph.addEdge(from: 1, to: 2, value: 0)
            graph.addEdge(from: 2, to: 1, value: 0)
            graph.addEdge(from: 2, to: 3, value: .max)
            var examined: [Int] = []
            let paths = graph.shortestPaths(
                from: 0,
                using: .dijkstra(weight: .value { $0 }).observing(.vertexExamined) { examined.append($0) }
            )
            #expect(examined == [0, 1, 2])
            #expect(paths.predecessors.keys.contains(0))
            #expect(paths.path(to: 2, in: graph)?.edges.count == 2)
            #expect(paths.distance(to: 2) == .finite(1))
            #expect(paths.distance(to: 3) == .infinite)
        }

        @Test func savedDijkstraTracksTheWinningParallelEdgeAndIsolatedVertices() throws {
            var graph = KeyedGraph<String, Void, UInt>()
            for city in ["A", "B", "C", "D"] { graph[city] = () }
            graph.addEdge(from: "A", to: "B", value: 9)
            let cheapEdge = graph.addEdge(from: "A", to: "B", value: 1)
            let cheap = try #require(cheapEdge)
            let lastEdge = graph.addEdge(from: "B", to: "C", value: 2)
            let last = try #require(lastEdge)
            var settled: [String] = []
            let saved = graph.shortestPaths(
                from: "A",
                using: .dijkstra(weight: .value { $0 }).observing(.vertexExamined) { settled.append($0) }
            )
            #expect(settled == ["A", "B", "C"])
            #expect(saved.path(to: "C", in: graph)?.edges == [cheap, last])
            #expect(saved.path(to: "A", in: graph)?.edges.isEmpty == true)
            #expect(saved.distance(to: "C") == .finite(3))
            #expect(saved.distance(to: "D") == .infinite)
            #expect(saved.distance(to: "E") == nil)
            #expect(saved.path(to: "D", in: graph) == nil)
            let signed = graph.shortestPaths(from: "A", using: .dijkstra(weight: .nonnegative(.uniform(1))))
            #expect(signed.distance(to: "C") == .finite(2))
        }
    #endif
}
