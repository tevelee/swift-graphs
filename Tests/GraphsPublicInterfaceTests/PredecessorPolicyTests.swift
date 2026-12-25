import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func aNamedGoalAndAPredicateRequireTheSameCompleteLevel() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 0)
        }
        let base = Dijkstra<WeightedGraph<Int, UInt>, UInt>(weight: .value)
        for limit in [2, 3] {
            let strategy = base.stoppingAfterExpanding(limit).recordingAllPredecessors()
            let expected = limit == 2 ? [] : [[0, 1]]
            #expect(graph.allShortestPaths(from: 0, to: 1, using: strategy).map(\.vertices) == expected)
            #expect(graph.allShortestPaths(from: 0, until: { $0 == 1 }, using: strategy).map(\.vertices) == expected)
        }
    }

    @Test func recordsOptimalPredecessorsThroughTheWholeGoalLevel() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 2)
            (0, 2, 2)
            (2, 1, 0)
            (1, 2, 0)
            (0, 1, 2)
            (0, 3, 5)
        }
        let base = Dijkstra<WeightedGraph<Int, UInt>, UInt>(weight: .value)
        let all = graph.allShortestPaths(from: 0, to: 1, using: .dijkstra(weight: .value).recordingAllPredecessors())
        #expect(all.count == 3)
        #expect(Set(all.map(\.vertices)) == [[0, 1], [0, 2, 1]])
        #expect(graph.allShortestPaths(from: 0, to: 1, using: base.excluding([2]).recordingAllPredecessors()).count == 2)
        #expect(graph.allShortestPaths(from: 0, to: 1, using: base.withinCost(1).recordingAllPredecessors()).isEmpty)
        #expect(graph.allShortestPaths(from: 0, to: 1, using: base.stoppingAfterExpanding(2).recordingAllPredecessors()).isEmpty)
        let closest = graph.allShortestPaths(from: 0, until: { $0 == 1 || $0 == 2 }, using: .dijkstra(weight: .value).recordingAllPredecessors())
        #expect(closest.count == 6)
    }
#endif

@Test func minimumHopCountsAndEnumerationShareAllowedEdges() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 3), (1, 3), (1, 3), (2, 4), (3, 1)])
    let routes = graph.allShortestPaths(from: 0, to: 3, using: .bfs().recordingAllPredecessors())
    #expect(routes.count == 3)
    #expect(graph.shortestPathCount(from: 0, to: 3, using: .bfs()) == 3)
    #expect(graph.shortestPathCount(from: 0, to: 3, as: UInt.self) == 3)
    #expect(graph.shortestPathCount(from: 0, to: 3, using: .bfs().stoppingAfterExpanding(2)) == nil)
    #expect(graph.shortestPathCount(from: 0, to: 0) == 1)
    #expect(graph.shortestPathCount(from: 3, to: 0) == 0)
    #expect(graph.allShortestPaths(from: 0, until: { $0 == 3 || $0 == 4 }, using: .bfs().recordingAllPredecessors()).count == 4)
    let restricted = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal { from, to in from != 2 || to != 3 }
    #expect(graph.allShortestPaths(from: 0, to: 3, using: restricted.recordingAllPredecessors()).count == 2)
    #expect(graph.shortestPathCount(from: 0, to: 3, using: restricted) == 2)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func boundedPredecessorsRetainZeroCostTiesAndParallelEdges() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (0, 2, 1)
            (2, 1, 0)
            (1, 2, 0)
            (0, 1, 1)
        }
        let routes = graph.allShortestPaths(from: 0, to: 1, using: .dial(maximumEdgeWeight: 1, weight: .value).recordingAllPredecessors())
        #expect(routes.count == 3)
        let goals = graph.allShortestPaths(from: 0, until: { $0 == 1 || $0 == 2 }, using: .zeroOneBFS(weight: .value).recordingAllPredecessors())
        #expect(goals.count == 6)
        #expect(graph.allShortestPaths(from: 0, to: 0, using: .zeroOneBFS(weight: .value).recordingAllPredecessors()).count == 1)
    }
#endif

@Test func countsOnlyExpandTheLayersBeforeTheDestination() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 3), (1, 3), (3, 4)])
    var observed: [Int] = []
    let count = graph.shortestPathCount(from: 0, to: 3, using: .bfs().observing(.vertexExamined) { observed.append($0) })
    #expect(count == 2)
    #expect(Set(observed) == [0, 1, 2])
}

@Test(arguments: [false, true])
func contextualBFSFollowsOnePathAndEndpointRulesRetainTies(reversed: Bool) {
    let graph = InlineGraph(edges: [(0, reversed ? 2 : 1), (0, reversed ? 1 : 2), (1, 3), (2, 3), (3, 4)])
    let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().withinHops(3).allowingTraversal { step in
        step.to != 4 || step.context.vertices(in: graph).contains(1)
    }.excluding([5])
    let expected = reversed ? nil : [0, 1, 3, 4]
    #expect(graph.shortestPath(from: 0, to: 4, using: bfs)?.vertices == expected)
    #expect(graph.shortestPaths(from: 0, using: bfs).path(to: 4, in: graph)?.vertices == expected)
    #expect(graph.shortestDistance(from: 0, to: 4, using: bfs) == (reversed ? nil : 3))
    let limited = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().excluding([5]).withinHops(3).allowing { _, _ in true }
    #expect(graph.shortestPathCount(from: 0, to: 4, using: limited) == 2)
    #expect(graph.allShortestPaths(from: 0, to: 4, using: limited.recordingAllPredecessors()).count == 2)
}

@Test func tiedBFSChecksTheWholeGoalLayerWithinItsBudget() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (2, 4), (3, 5)])
    let strategy = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().stoppingAfterExpanding(3)
    let goals = graph.allShortestPaths(from: 0, until: { $0 >= 3 }, using: strategy.recordingAllPredecessors())
    #expect(Set(goals.map(\.vertices)) == [[0, 1, 3], [0, 2, 3], [0, 2, 4]])
    #expect(graph.shortestPathCount(from: 0, to: 3, using: strategy) == 2)
    #expect(graph.shortestPathCount(from: 0, to: 5, using: strategy) == nil)
}

@Test func contextualBFSPreservesLaterTraversalRulesAndLimits() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4)])
    let strategy = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>()
        .allowingTraversal { $0.from != 0 || $0.to != 2 }
        .allowingTraversal { $0.context.depth() < 4 }
        .withinHops(3)
    #expect(graph.traverse(from: 0, using: strategy).vertices == [0, 1, 2, 3])
    #expect(graph.shortestDistances(from: 0, using: strategy) == [0: 0, 1: 1, 2: 2, 3: 3])
    var map = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
    graph.shortestDistances(from: 0, storingIn: &map, using: strategy.stoppingAfterExpanding(2))
    #expect(map[1] == 1 && map[2] == nil)
    #expect(graph.shortestPath(from: 0, to: 2, using: strategy.stoppingAfterDiscovering(2)) == nil)
    let tree = graph.shortestPaths(from: 0, using: .bfs().allowingTraversal { $0.from != 0 || $0.to != 2 })
    #expect(tree.path(to: 2, in: graph)?.vertices == [0, 1, 2])
}
