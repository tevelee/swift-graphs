import Graphs
import Testing

/// Every shortest path query counts edges when it has no arguments. Pass `weight:` to minimize a cost.
struct ShortQueryFormTests {
    /// The direct road to the goal has the highest cost.
    private let roads = WeightedGraph<String, UInt>(vertices: ["Island"]) {
        ("West", "Goal", 90)
        ("West", "Middle", 10)
        ("Middle", "Goal", 20)
        ("East", "Village", 1)
        ("Village", "Middle", 2)
    }

    @Test func severalSourcesUseTheFewestEdges() {
        #expect(roads.shortestPath(fromAnyOf: ["East", "West"], to: "Goal")?.vertices == ["West", "Goal"])
        #expect(roads.shortestPath(fromAnyOf: ["East", "Goal"], to: "Goal")?.vertices == ["Goal"])
        #expect(roads.shortestPath(fromAnyOf: ["East", "West"], to: "Island") == nil)
        #expect(roads.shortestPath(fromAnyOf: [], to: "Goal") == nil)
    }

    @Test func oneSourceKeepsTheFewestEdgesToEveryVertex() throws {
        let saved = roads.shortestPaths(from: "West")
        #expect(saved.source == "West")
        #expect(saved.path(to: "Goal", in: roads)?.vertices == ["West", "Goal"])
        #expect(saved.distance(to: "Goal") == .finite(1))
        #expect(saved.path(to: "Island", in: roads) == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func severalSourcesMinimizeTheWeight() {
            #expect(roads.shortestPath(fromAnyOf: ["East", "West"], to: "Goal", weight: .value)?.vertices == ["East", "Village", "Middle", "Goal"])
            #expect(roads.shortestPath(fromAnyOf: ["East", "West"], to: "Island", weight: .value) == nil)
        }

        @Test func oneSourceKeepsTheLowestCostToEveryVertex() {
            let saved = roads.shortestPaths(from: "West", weight: .value)
            #expect(saved.path(to: "Goal", in: roads)?.vertices == ["West", "Middle", "Goal"])
            #expect(saved.distance(to: "Goal") == .finite(30))
        }

        @Test func signedWeightsKeepTheirTypeInTheResult() {
            let prices = WeightedGraph<Int, Double> { (0, 1, 2.5) }
            let saved = prices.shortestPaths(from: 0, weight: .nonnegative(.value))
            #expect(saved.distance(to: 1) == .finite(2.5))
        }
    #endif
}
