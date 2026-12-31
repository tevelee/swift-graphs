import Graphs
import Testing

struct EccentricityMapTests {
    @Test func treeDistancesGroupStopsByTheirFarthestDestination() throws {
        let line = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (1, 2, 1)])
        let tree = try #require(line.undirected().tree())
        let reach = tree.eccentricities()
        let stops = [1, 0, 2, 3, 0]
        #expect(stops.grouped(by: reach) == [.finite(1): [1], .finite(2): [0, 2, 0], nil: [3]])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func savedCostsDistinguishInfiniteFromMissingWithoutRepeatingSearches() {
            let graph = InlineGraph<Int?, SimpleEdge<Int?>>(edges: [(nil, 1), (nil, 2)])
            var visits = 0
            let reach = graph.distanceMetrics.eccentricities(using: .bfs().observing(.vertexExamined) { _ in visits += 1 })
            let originalVisits = visits
            let stops: [Int?] = [nil, 1, 2, 3]
            #expect(stops.map(reach) == [.finite(1), .infinite, .infinite, nil])
            #expect(reach[nil] == reach.radius)
            #expect(reach[1] == reach.diameter)
            #expect(visits == originalVisits)
        }

        @Test func interruptedRunsHaveNoSavedCosts() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let reach = graph.distanceMetrics.eccentricities(using: .bfs().stoppingAfterExpanding(1))
            #expect(!reach.isComplete)
            #expect([0, 1, 2].map(reach) == [nil, nil, nil])
        }
    #endif
}
