import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func aNamedGoalAndAPredicateRequireTheSameCompleteLevel() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 0)
        }
        let base = DijkstraSearch<WeightedGraph<Int, UInt>, UInt>(weight: .value)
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
        let base = DijkstraSearch<WeightedGraph<Int, UInt>, UInt>(weight: .value)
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
