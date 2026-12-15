import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    @Test func eccentricitiesListFilteredVerticesOnce() {
        let count = 100
        var checks = 0
        let graph = InlineGraph(vertices: 0 ..< count) { _ in [Int]() }.filterVertices { _ in
            checks += 1
            return true
        }
        let result = graph.eccentricities(using: .bfs())
        #expect(result.values.count == count)
        #expect(result.diameter == .infinite)
        // One listing and one outgoing incidence query per isolated vertex.
        #expect(checks <= 2 * count)
    }

    @Test func commonDistanceMetricsAgreeWithUnweightedCloseness() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let scores = graph.centrality(using: .closeness(using: .bfs()))
        #expect(scores.values == graph.centrality(using: .closeness()).values)
        #expect(scores.values[0] == 2.0 / 3.0)
        #expect(scores.values[1] == 0)
        #expect(graph.centrality(using: .harmonic()).values == [0: 1.5, 1: 1, 2: 0])
        let metrics = graph.eccentricities(using: .bfs())
        #expect(metrics.radius == .finite(2))
        #expect(metrics.diameter == .infinite)
        #expect(graph.eccentricity(of: 0, using: .bfs()) == metrics.values[0])
        #expect(graph.diameter(using: .bfs()) == metrics.diameter)
        #expect(InlineGraph<Int, SimpleEdge<Int>>().radius(using: .bfs()) == nil)
    }
#endif

#if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_PATHFINDING)
    @Test func distanceStrategiesPreserveWeightsAndSkipZeroReciprocals() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 2, 2)
            (0, 2, 5)
            (2, 0, 1)
        }
        let scores = graph.centrality(using: .closeness(using: .dial(maximumEdgeWeight: 5, weight: .value)))
        #expect(scores.values[0] == 0.5)
        let other = graph.centrality(using: .closeness(using: .dijkstra(weight: .nonnegative(.value))))
        #expect(other.values == scores.values)
        let metrics = graph.eccentricities(using: .dial(maximumEdgeWeight: 5, weight: .value))
        #expect(metrics.radius == .finite(2))
        #expect(metrics.diameter == .finite(3))
        let zeros = WeightedGraph<Int, UInt> {
            (0, 1, 0)
            (1, 0, 0)
        }
        #expect(zeros.centrality(using: .closeness(using: .dijkstra(weight: .value))).values[0] == 0)
        #expect(zeros.centrality(using: .harmonic(using: .dijkstra(weight: .value))).values[1] == 0)
        let decimal = WeightedGraph<Int, Double> { (0, 1, 0.5) }
        var seen: [Int] = []
        let weighted = decimal.centrality(using: .harmonic(using: .dijkstra(weight: .nonnegative(.value))).observing(.vertexExamined) { seen.append($0) })
        #expect(weighted.values[0] == 2)
        #expect(seen == [0, 1, 1])
    }
#endif

#if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_PATHFINDING)
    @Test func finiteMeanSurvivesOverflowOfTheDistanceSum() throws {
        let graph = WeightedGraph<Int, Double> {
            (0, 1, 1e308)
            (0, 2, 1e308)
        }
        let scores = graph.centrality(using: .closeness(using: .dijkstra(weight: .nonnegative(.value))))
        let score = try #require(scores.values[0])
        #expect(abs(score * 1e308 - 1) < 1e-14)
    }
#endif
