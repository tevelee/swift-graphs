import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func boundedDijkstraDoesNotExpandExpensiveVertices() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            expanded.append(v)
            return [[1, 2], [3], [], []][v]
        }
        let visits = graph.search(from: 0, using: .dijkstra(weight: .edge { $0.destination == 2 ? UInt(3) : ($0.source == 0 ? 1 : 0) }).withinCost(1))
        #expect(visits.map(\.currentVertex) == [0, 1, 3])
        #expect(expanded == [0, 1, 3])
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func limitPreventsOverflowOnRejectedEdges() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let visits = graph.search(from: 0, using: .dijkstra(weight: .edge { $0.source == 0 ? UInt8(2) : UInt8.max }).withinCost(2).withinCost(5))
        #expect(visits.map(\.currentVertex) == [0, 1])
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func roundedSumAtLimitIsIncluded() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let visits = graph.search(from: 0, using: .dijkstra(weight: .nonnegativeEdge { $0.source == 0 ? 0.8 : 0.2 }).withinCost(1.0))
        #expect(visits.map(\.currentVertex) == [0, 1, 2])
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func genericCostLimitUsesActualDistanceBeforeEvaluatingTheHeuristic() {
        func affordable<S: CostLimitConfigurable>(_ strategy: S) -> S where S.Weight == UInt {
            strategy.withinCost(2).withinCost(10)
        }
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3)])
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge {
            $0.destination == 2 ? 3 : ($0.source == 0 ? 2 : 0)
        }
        var estimates: [Int] = []
        let heuristic = Heuristic<InlineGraph<Int, SimpleEdge<Int>>, UInt> { vertex, _ in
            estimates.append(vertex)
            return 50
        }
        let base = AStarSearch(edgeWeight: weight, heuristic: heuristic, calculateTotalCost: { cost, estimate in Double(cost + estimate) })
        let visits = graph.search(from: 0, using: affordable(base))
        #expect(visits.map(\.currentVertex) == [0, 1, 3])
        #expect(!estimates.contains(2))
        #expect(Set(graph.search(from: 0, using: base).map(\.currentVertex)) == [0, 1, 2, 3])
        let uniform = graph.search(from: 0, using: affordable(UniformCostSearchAlgorithm(edgeWeight: weight)))
        #expect(uniform.map(\.currentVertex) == [0, 1, 3])
        let dijkstra = graph.search(from: 0, using: affordable(DijkstraSearch(edgeWeight: weight)))
        #expect(dijkstra.map(\.currentVertex) == [0, 1, 3])
    }

    @Test func weightedLimitsKeepZeroCostContinuationsAndRejectOverflow() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt8>.edge {
            $0.source == 0 ? .max : ($0.source == 1 ? 0 : 1)
        }
        let uniform = graph.search(from: 0, using: .uniformCostSearch(weight: weight).withinCost(.max))
        let informed = graph.search(from: 0, using: .aStar(weight: weight, heuristic: .uniform(0)).withinCost(.max))
        #expect(uniform.map(\.currentVertex) == [0, 1, 2])
        #expect(informed.map(\.currentVertex) == [0, 1, 2])
    }

    @Test func goalQueriesKeepLimitsPoliciesAndObservations() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            expanded.append(v)
            return [[1, 2, 3], [4], [], [], []][v]
        }
        var seen: [Int] = []
        var priced: [Int] = []
        func price(_ edge: SimpleEdge<Int>) -> UInt {
            priced.append(edge.destination)
            return edge.source == 1 ? 0 : (edge.destination == 2 ? 4 : 3)
        }
        let cost = graph.shortestDistance(
            from: 0,
            to: 4,
            using: .dijkstra(weight: .edge(price))
                .excluding([3]).withinCost(3).withinCost(5).observing(.vertexExamined) { seen.append($0) }
        )
        #expect(cost == 3)
        #expect(expanded == [0, 1, 4] && seen == expanded)
        #expect(priced == [1, 2, 4])
        expanded.removeAll()
        let missing = graph.shortestPath(from: 0, until: { $0 == 4 }, using: .dijkstra(weight: .unit).withinCost(1))
        #expect(missing == nil && !expanded.contains(4))
        let allowed = graph.shortestPath(from: 0, to: 4, using: .aStar(weight: .unit, heuristic: .uniform(0)).withinCost(2))
        #expect(allowed?.vertices == [0, 1, 4])
        #expect(graph.shortestDistance(from: 0, until: { $0 == 4 }, using: .aStar(weight: .unit, heuristic: .uniform(0)).withinCost(1)) == nil)
    }

    @Test func configuredDijkstraAgreesAcrossSavedAndDirectQueries() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 3)
            (1, 2, 0)
            (0, 3, 1)
            (2, 4, 1)
        }
        let base = DijkstraShortestPathAlgorithm<WeightedGraph<Int, UInt>, UInt>(weight: .value)
        let limited = base.withinCost(3).excluding([3])
        #expect(graph.shortestDistances(from: 0, using: limited) == [0: 0, 1: 3, 2: 3])
        let paths = graph.shortestPaths(from: 0, using: limited)
        #expect(paths.distance(to: 3) == .infinite && paths.distance(to: 4) == .infinite)
        #expect(paths.path(to: 2, in: graph)?.vertices == [0, 1, 2])
        #expect(graph.shortestDistance(from: 0, to: 4, using: limited) == nil)
        #expect(graph.shortestDistance(from: 0, to: 4, using: base) == 4)
    }
#endif
