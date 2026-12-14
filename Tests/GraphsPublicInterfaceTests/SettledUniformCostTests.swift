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
