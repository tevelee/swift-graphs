import Graphs
import Testing

struct ShortestPathStrategyTests {
    @Test func defaultDistancesCountEdgesEvenWhenCheaperRoutesTakeMoreSteps() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 2, 9)
            (0, 1, 1)
            (1, 2, 2)
            (3, 2, 7)
        }
        let stations = graph.fromAnyOf([0, 3])
        let hops: Int? = graph.shortestDistance(from: 0, to: 2)
        #expect(hops == 1)
        #expect(hops == graph.shortestPath(from: 0, to: 2)?.edges.count)
        #expect(graph.shortestDistances(from: 0) == [0: 0, 1: 1, 2: 1])
        #expect(stations.shortestDistance(to: 2) == 1)
        #expect(stations.shortestDistances() == [0: 0, 1: 1, 2: 1, 3: 0])
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(graph.shortestDistance(from: 0, to: 2, weight: .value) == 3)
            #expect(stations.shortestDistances(weight: .value)[2] == 3)
        #endif
    }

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
            var graph = KeyedGraph<Int, NoValue, UInt>()
            for vertex in 0 ... 3 { graph.addVertex(vertex) }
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

        @Test func savedDijkstraTracksTheWinningParallelEdgeAndIsolatedVertices() {
            var graph = KeyedGraph<String, NoValue, UInt>()
            for city in ["A", "B", "C", "D"] { graph.addVertex(city) }
            graph.addEdge(from: "A", to: "B", value: 9)
            let cheap = graph.addEdge(from: "A", to: "B", value: 1)
            let last = graph.addEdge(from: "B", to: "C", value: 2)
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
