import Graphs
import Testing

struct AllPairsEccentricityTests {
    private typealias Table = AllPairsShortestPaths<Int, Int, Int>

    @Test func aSavedTableNeedsNoFurtherSearch() {
        let routes = InlineGraph<Int?, SimpleEdge<Int?>>(edges: [(nil, 1), (1, 2)])
        var examined = 0
        let table = routes.shortestPathsForAllPairs(using: .bfs().allPairs().observing(.vertexExamined) { _ in examined += 1 })
        let before = examined
        let reach: Eccentricities<Int?, Int> = table.eccentricities()
        #expect(reach.isComplete)
        #expect(reach[nil] == .finite(2))
        #expect(reach[1] == .infinite)
        #expect(reach[9] == nil)
        #expect(reach.center == [nil])
        #expect(reach.periphery == [1, 2])
        #expect(reach.radius == .finite(2))
        #expect(reach.diameter == .infinite)
        #expect(examined == before && before > 0)
    }

    @Test func anEmptyTableRetainsItsOutcome() {
        let empty = Table(status: .complete).eccentricities()
        #expect(empty.isComplete && empty.radius == nil && empty.diameter == nil)
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let partial = graph.shortestPathsForAllPairs(using: .bfs().stoppingAfterExpanding(1).allPairs())
        #expect(!partial.eccentricities().isComplete)
        #expect(!Table(status: .negativeCycle).eccentricities().isComplete)
    }

    @Test func missingPairsCannotStandInForUnreachableDestinations() {
        let complete: [Int: Cost<Int>] = [0: .finite(0), 1: .infinite]
        for row in [[1: Cost<Int>.finite(0)], [1: .finite(0), 2: .infinite], [0: .infinite, 1: .finite(0), 2: .infinite]] {
            let reach = Table(distances: [0: complete, 1: row], predecessors: [:]).eccentricities()
            #expect(!reach.isComplete)
            #expect(reach.values.isEmpty && reach.center.isEmpty && reach.periphery.isEmpty)
        }
        let disconnected = Table(distances: [0: complete, 1: [0: .infinite, 1: .finite(0)]], predecessors: [:]).eccentricities()
        #expect(disconnected.isComplete)
        #expect(disconnected.center == [0, 1])
        #expect(disconnected.periphery == disconnected.center)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func signedCostsIncludeTheZeroLengthTrip() {
            let graph = WeightedGraph<Int, Int>(edges: [(0, 1, -3), (1, 0, 4)])
            for table in [
                graph.shortestPathsForAllPairs(using: .johnson(weight: .value)),
                graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value)),
                graph.shortestPathsForAllPairs(using: .bellmanFord(weight: .value).allPairs()),
            ] {
                let reach = table.eccentricities()
                #expect(reach.values == [0: .finite(0), 1: .finite(4)])
            }
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func savedAndFreshSearchesAgreeOnEveryThreeVertexDigraph() {
            let edges = [(0, 1), (0, 2), (1, 0), (1, 2), (2, 0), (2, 1)]
            for mask in 0 ..< 64 {
                let links = edges.indices.filter { mask & (1 << $0) != 0 }.map { edges[$0] }
                let graph = InlineGraph(vertices: [0, 1, 2], edges: links)
                let saved = graph.shortestPathsForAllPairs(using: .bfs().allPairs()).eccentricities()
                let fresh = graph.distanceMetrics.eccentricities(using: .bfs())
                #expect(saved.isComplete && saved.values == fresh.values, "Edges: \(links)")
            }
        }
    #endif
}
