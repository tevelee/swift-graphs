import Graphs
import Testing

struct EccentricitySetsTests {
    @Test func aTreeKeepsBothCentersAndEveryPeripheralVertex() throws {
        let line = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (1, 2, 1), (2, 3, 1)])
        let tree = try #require(line.undirected().tree())
        let hops = tree.eccentricities()
        #expect(hops.center == [1, 2])
        #expect(hops.periphery == [0, 3])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func setsUseOutgoingDistancesAndKeepInfiniteTies() {
            let graph = InlineGraph(edges: [(0, 1), (0, 2)])
            var visits = 0
            let saved = graph.distanceMetrics.eccentricities(using: .bfs().observing(.vertexExamined) { _ in visits += 1 })
            let originalVisits = visits
            #expect(saved.center == [0])
            #expect(saved.periphery == [1, 2])
            #expect(visits == originalVisits)

            let disconnected = InlineGraph(edges: [(0, 1), (2, 3)]).distanceMetrics.eccentricities(using: .bfs())
            #expect(disconnected.center == [0, 1, 2, 3])
            #expect(disconnected.periphery == disconnected.center)
        }

        @Test func emptyAndInterruptedRunsHaveNoExtremalVertices() {
            let empty = InlineGraph<Int, SimpleEdge<Int>>().distanceMetrics.eccentricities(using: .bfs())
            #expect(empty.isComplete && empty.center.isEmpty && empty.periphery.isEmpty)
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let unfinished = graph.distanceMetrics.eccentricities(using: .bfs().stoppingAfterExpanding(1))
            #expect(!unfinished.isComplete && unfinished.center.isEmpty && unfinished.periphery.isEmpty)
        }

        @Test func aNilVertexCanBeTheCenter() {
            let graph = InlineGraph<Int?, SimpleEdge<Int?>>(edges: [(nil, 1), (nil, 2)])
            let saved = graph.distanceMetrics.eccentricities(using: .bfs())
            #expect(saved.center == [nil])
            #expect(saved.periphery == [1, 2])
        }
    #endif
}
