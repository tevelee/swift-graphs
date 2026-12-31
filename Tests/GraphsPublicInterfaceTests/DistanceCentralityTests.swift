import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        private final class Ring: IncidenceGraph, EdgeListGraph, VertexListGraph {
            let vertexCount = 5
            let edgeCount = 5
            var listings = 0
            var edgeListings = 0
            var opened: [Int] = []

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((listings == 1 ? [0, 1, 2, 3, 4] : []).makeIterator())
            }
            func edges() -> AnyIterator<Int> {
                edgeListings += 1
                return AnyIterator((edgeListings == 1 ? [0, 1, 2, 3, 4] : []).makeIterator())
            }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { (edge + 1) % vertexCount }
            func outDegree(of vertex: Int) -> Int { 1 }
            func outgoingEdges(of vertex: Int) -> [Int] {
                let repeated = opened.contains(vertex)
                opened.append(vertex)
                return repeated ? [] : [vertex]
            }
        }

        @Test func distanceMeasuresReuseTheListingWithSignedStrategies() {
            func check(_ strategy: some ShortestDistancesAlgorithm<Ring, Int>) {
                let single = Ring()
                #expect(single.distanceMetrics.eccentricity(of: 0, using: strategy) == .finite(4))
                let all = Ring()
                let result = all.distanceMetrics.eccentricities(using: strategy)
                #expect(result.values.count == 5 && result.radius == .finite(4) && result.diameter == .finite(4))
                let graph = Ring()
                let scores = graph.centrality(using: .closeness(using: strategy))
                #expect(scores.values.count == 5 && scores.values.values.allSatisfy { $0 == 0.4 })
                for input in [single, all, graph] {
                    #expect(input.listings == 1)
                    #expect(input.edgeListings == 1 || input.opened == [0, 1, 2, 3, 4])
                }
            }

            var examined = 0
            check(SPFA<Ring, Int>(weight: .uniform(1)).observing(.edgeExamined) { _ in examined += 1 })
            #expect(examined == 55)
            check(BellmanFord<Ring, Int>(weight: .uniform(1)).distancesOnly())
        }
    #endif

    @Test func repeatedVerticesCountOnceAsSourcesAndDestinations() {
        let ring = LazyIncidenceGraph { (vertex: Int) in [(vertex + 1) % 3] }
        let graph = ring.withVertices([2, 0, 2, 1, 0])
        var examined: [Int] = []
        let metrics = graph.distanceMetrics.eccentricities(using: .bfs().observing(.vertexExamined) { examined.append($0) })

        #expect(metrics.values == [0: .finite(2), 1: .finite(2), 2: .finite(2)])
        #expect(metrics.radius == .finite(2))
        #expect(metrics.diameter == .finite(2))
        #expect(examined == [2, 0, 1, 0, 1, 2, 1, 2, 0])
        #expect(graph.distanceMetrics.eccentricity(of: 2, using: .bfs()) == .finite(2))
        #expect(graph.distanceMetrics.eccentricity(of: 3, using: .bfs()) == nil)

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            #expect(graph.distanceMetrics.eccentricity(of: 0, weight: .uniform(UInt(2))) == .finite(4))
            #expect(graph.distanceMetrics.diameter(weight: .uniform(UInt(2))) == .finite(4))
        #endif
    }

    @Test func eccentricitiesListFilteredVerticesOnce() {
        let count = 100
        var checks = 0
        let graph = InlineGraph(vertices: 0 ..< count) { _ in [Int]() }.filterVertices { _ in
            checks += 1
            return true
        }
        let queries = graph.distanceMetrics
        #expect(checks == 0)
        let result = queries.eccentricities(using: .bfs())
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
        let metrics = graph.distanceMetrics.eccentricities(using: .bfs())
        #expect(metrics.radius == .finite(2))
        #expect(metrics.diameter == .infinite)
        #expect(graph.distanceMetrics.eccentricity(of: 0, using: .bfs()) == metrics.values[0])
        #expect(graph.distanceMetrics.diameter(using: .bfs()) == metrics.diameter)
        #expect(InlineGraph<Int, SimpleEdge<Int>>().distanceMetrics.radius(using: .bfs()) == nil)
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
        let metrics = graph.distanceMetrics.eccentricities(using: .dial(maximumEdgeWeight: 5, weight: .value))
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
