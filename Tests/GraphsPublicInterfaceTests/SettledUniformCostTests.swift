import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func uniformCostReusesTheSearchedGraphAndSupportsGoals() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 4)
            (0, 2, 1)
            (2, 1, 1)
        }
        let visits = graph.search(from: 0, using: .uniformCostSearch(weight: .value))
        let routes = visits.settledPaths()
        #expect(routes.path(to: 1)?.vertices == [0, 2, 1])
        #expect(routes.paths()[2]?.vertices == [0, 2])
        #expect(graph.shortestDistance(from: 0, to: 1, using: .uniformCostSearch(weight: .value)) == 2)
        #expect(graph.shortestPath(from: 0, to: 1, using: .uniformCostSearch(weight: .value))?.vertices == [0, 2, 1])
        #expect(graph.shortestPath(from: 0, until: { $0 == 1 }, using: .uniformCostSearch(weight: .value).withinCost(1)) == nil)
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func uniformCostProjectsFinalVisitsAndKeepsEqualArrivals() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 2, 1)
            (2, 1, 0)
            (1, 0, 1)
        }
        let costs = graph.shortestDistances(from: 0, using: .uniformCostSearch(weight: .value))
        #expect(costs == [0: 0, 1: 1, 2: 1])
        let row = graph.shortestPaths(from: 0, using: .uniformCostSearch(weight: .value))
        #expect(row.distance(to: 1) == .finite(1))
        let table = graph.shortestPathsForAllPairs(using: .uniformCostSearch(weight: .value).allPairs())
        #expect(table.distance(from: 1, to: 2) == .finite(2))
        let routes = graph.allShortestPaths(from: 0, to: 1, using: .uniformCostSearch(weight: .value).recordingAllPredecessors())
        #expect(routes.count == 2)
        let short = graph.shortestPaths(from: 0, using: .uniformCostSearch(weight: .value).stoppingAfterExpanding(1))
        #expect(short.distance(to: 1) == .infinite)
    }
#endif
