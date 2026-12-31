import Graphs
import Testing

struct LazyGraphQueryTests {
    @Test func tiedRoutesDeferSearchAndTransformations() {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            opened.append(vertex)
            return [[1, 1, 2], [3], [3], []][vertex]
        }
        var inspected = 0
        let paths = graph.lazy.allShortestPaths(from: 0, to: 3)
        let candidates = paths.filter { _ in
            inspected += 1
            return true
        }.map(\.vertices)
        var iterator = candidates.makeIterator()
        #expect(opened.isEmpty)
        #expect(inspected == 0)
        #expect(iterator.next() == [0, 1, 3])
        #expect(inspected == 1)
        #expect(iterator.next() == [0, 1, 3])
        #expect(inspected == 2)
        #expect(opened == [0, 1, 2])
        #expect(Array(candidates.prefix(1)) == [[0, 1, 3]])
        #expect(inspected == 3)
        #expect(opened == [0, 1, 2, 0, 1, 2])
        let configured = graph.lazy.allShortestPaths(from: 0, to: 3, using: .bfs().recordingAllPredecessors())
        #expect(Array(configured.map(\.edges)) == graph.shortestPathSequence(from: 0, to: 3).map(\.edges))
    }

    @Test func defaultRowsWaitForDemandAndLeaveOtherComponentsUnread() {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            opened.append(vertex)
            return vertex == 0 ? [1] : []
        }.withVertices(0 ... 2)
        let distances = graph.lazy.shortestDistancesForAllPairs().map(\.source)
        let paths = graph.lazy.shortestPathsForAllPairs().map(\.source)
        #expect(opened.isEmpty)
        #expect(Array(distances.prefix(1)) == [0])
        #expect(opened == [0, 1])
        opened.removeAll()
        #expect(Array(paths.prefix(1)) == [0])
        #expect(opened == [0, 1])
    }

    @Test func rowTransformationsStartOnlyRequestedSources() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        var seen: [Int] = []
        let rows = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs().observing(.vertexExamined) { seen.append($0) })
        let complete = rows.filter(\.isComplete).map(\.source)
        #expect(seen.isEmpty)
        #expect(Array(complete.prefix(1)) == [0])
        #expect(seen == [0, 1, 2])

        let paths = graph.lazy.shortestPathsForAllPairs(repeating: .bfs().observing(.vertexExamined) { seen.append($0) })
        let routes = paths.map { $0.path(to: 2, in: graph)?.vertices }
        #expect(Array(routes.prefix(1)) == [[0, 1, 2]])
        #expect(seen == [0, 1, 2, 0, 1, 2])
        let limited = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs().stoppingAfterExpanding(1))
        #expect(Array(limited.map(\.isComplete)) == [false, false, true])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func observingDoesNotForceEveryTiedPath() {
            let roads = WeightedGraph<Int, UInt>(edges: [(0, 3, 5), (0, 1, 1), (0, 2, 1), (1, 2, 0), (1, 3, 1), (2, 3, 1)])
            var found = 0
            let paths = roads.lazy.allShortestPaths(from: 0, to: 3, weight: .value).observing { event in
                if case .pathFound = event { found += 1 }
            }
            let options = paths.filter { $0.vertices.count > 2 }.map(\.vertices)
            #expect(found == 0)
            #expect(Array(options.prefix(2)).count == 2)
            #expect(found == 2)
            let configured = roads.lazy.allShortestPaths(from: 0, to: 3, using: .dijkstra().recordingAllPredecessors())
            #expect(Array(configured.map(\.vertices)) == Array(options))
            #expect(found == 5)
            let rows = roads.lazy.shortestPathsForAllPairs(repeating: .dijkstra())
            #expect(Array(rows.map(\.source)) == Array(roads.vertices()))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func componentsPreserveTraversalOrderAndObservers() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1), (1, 0, 1), (1, 2, 1), (3, 4, 1)])
            let groups = graph.lazy
            #expect(Array(groups.connectedComponents()) == Array(graph.connectedComponentSequence()))
            #expect(Array(groups.connectedComponents(using: .dfs())) == graph.connectedComponents().components)
            #expect(Array(groups.stronglyConnectedComponents()) == graph.stronglyConnectedComponents(using: .tarjan()).components)
            var callbacks: [String] = []
            let components = groups.stronglyConnectedComponents(using: .tarjan().observing(.componentFinished) { _ in callbacks.append("strategy") })
                .observing(.componentFinished) { _ in callbacks.append("sequence") }
            let first = components.filter { !$0.isEmpty }.prefix(1)
            #expect(callbacks.isEmpty)
            #expect(Array(first) == [[2]])
            #expect(callbacks == ["strategy", "sequence"])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
        @Test func cliquesRespectStrategyOptionsAndDemand() {
            let graph = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (3, 4)])
            var visited = 0
            let cliques = graph.lazy.cliques().map { clique in
                visited += 1
                return Set(clique)
            }
            #expect(visited == 0)
            #expect(Array(cliques.prefix(1)).count == 1)
            #expect(visited == 1)
            #expect(Array(cliques) == graph.maximalCliques().map { Set($0) })
            let pairs = graph.lazy.cliques(using: .bronKerbosch().minimumSize(2).requiringReciprocalEdges())
            #expect(Array(pairs.map { Set($0) }) == [[0, 1]])
        }
    #endif
}
