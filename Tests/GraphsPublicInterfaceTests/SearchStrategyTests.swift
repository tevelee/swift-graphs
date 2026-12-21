import Graphs
import Testing

struct SearchStrategyTests {
    @Test func aSavedStrategyUsesTheGraphPassedToEachSearch() {
        let east = InlineGraph(edges: [(0, 1), (1, 2)])
        let west = InlineGraph(edges: [(0, 3), (3, 4)])
        let nearby = east.searchStrategy(.bfs().withinHops(1))
        #expect(east.traverse(from: 0, using: nearby).vertices == [0, 1])
        #expect(west.search(from: 0, using: nearby).map(\.currentVertex) == [0, 3])
        #expect(east.search(from: 1, using: nearby).map(\.currentVertex) == [1, 2])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func aSavedStrategyRetainsItsWeightTypeAndModifiers() {
            let roads = WeightedGraph<String, UInt> {
                ("Home", "School", 8)
                ("Home", "Park", 2)
                ("Park", "School", 3)
            }
            let fastest = roads.searchStrategy(.dijkstra())
            let nearby = fastest.withinCost(3)
            #expect(roads.shortestDistance(from: "Home", to: "School", using: fastest) == 5)
            let paths = roads.search(from: "Home", using: nearby).settledPaths()
            #expect(paths.distance(to: "Park") == 2)
            #expect(paths.distance(to: "School") == nil)
        }
    #endif
}
