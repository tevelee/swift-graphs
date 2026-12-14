import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func shortestPathInitializerReferencesRemainUnambiguous() {
        typealias G = InlineGraph<Int, SimpleEdge<Int>>
        let graph = G(edges: [(0, 1)])
        let dijkstra = DijkstraShortestPathAlgorithm<G, UInt>.init
        let aStar = AStarShortestPathAlgorithm<G, UInt, UInt, UInt>.init
        let yen = YenShortestPath<G, UInt>.init
        let johnson = JohnsonShortestPath<G, UInt>.init
        #expect(graph.shortestPath(from: 0, to: 1, using: dijkstra(.unit))?.vertices == [0, 1])
        #expect(graph.shortestPath(from: 0, to: 1, using: aStar(.unit, .uniform(0), +))?.vertices == [0, 1])
        #expect(graph.shortestPath(from: 0, to: 1, using: yen(.unit))?.vertices == [0, 1])
        #expect(graph.shortestPath(from: 0, to: 1, using: johnson(.unit))?.vertices == [0, 1])
    }

    @Test func oneWeightedStrategySupportsVisitsPathsAndDistances() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3)])
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.unit
        let dijkstra = DijkstraSearch(edgeWeight: weight).withinCost(2).disallowing { $0 == 0 && $1 == 2 }
        let informed = AStarSearch(edgeWeight: weight, heuristic: .uniform(UInt(0)), calculateTotalCost: +)
            .withinCost(2).disallowing { $0 == 0 && $1 == 2 }
        let order = graph.search(from: 0, using: dijkstra).map(\.currentVertex)
        #expect(order == [0, 1, 2])
        #expect(graph.search(from: 0, using: informed).map(\.currentVertex) == order)
        #expect(graph.shortestPath(from: 0, to: 2, using: dijkstra)?.vertices == order)
        #expect(graph.shortestDistance(from: 0, to: 2, using: dijkstra) == 2)
        #expect(graph.shortestDistance(from: 0, to: 2, using: informed) == 2)
        #expect(graph.shortestPath(from: 0, until: { $0 == 2 }, using: informed)?.vertices == order)
        #expect(graph.shortestPath(from: 0, to: 2, using: informed.stoppingAfterExpanding(2)) == nil)
        #expect(graph.shortestPaths(from: 0, using: dijkstra).distance(to: 3) == .infinite)
        #expect(graph.shortestDistances(from: 0, using: dijkstra) == [0: 0, 1: 1, 2: 2])
    }

    @Test func budgetedDijkstraSavesOnlySettledVertices() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 2, 5)
            (1, 2, 1)
            (2, 3, 10)
        }
        let strategy = DijkstraSearch<WeightedGraph<Int, UInt>, UInt>(weight: .value)
        var examined: [Int] = []
        let capped = strategy.stoppingAfterExpanding(3).observing(.vertexExamined) { examined.append($0) }
        let paths = graph.shortestPaths(from: 0, using: capped)
        #expect(examined == [0, 1, 2])
        #expect(paths.path(to: 2, in: graph)?.vertices == [0, 1, 2])
        #expect(paths.distance(to: 3) == .infinite)
        #expect(!paths.predecessors.keys.contains(3))
        #expect(graph.shortestDistances(from: 0, using: capped) == [0: 0, 1: 1, 2: 2])
        #expect(graph.shortestDistances(from: 0, using: strategy.stoppingAfterExpanding(0)).isEmpty)
        #expect(graph.shortestDistance(from: 0, to: 3, using: strategy.stoppingAfterExpanding(4)) == 12)
    }
#endif
