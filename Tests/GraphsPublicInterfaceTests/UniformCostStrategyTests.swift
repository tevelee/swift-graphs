import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func uniformCostSkipsSettledDestinationsAndSharesSettledPaths() {
        let graph = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (1, 3)])
        var reads: [Int] = []
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            reads.append(edge.destination)
            return 1
        }
        let dijkstra = DijkstraSearch(weight: weight).excluding([3]).withinCost(2)
        let uniform = dijkstra.skippingSettledDestinations()
        let visits = graph.search(from: 0, using: uniform)
        let saved = visits.settledPaths()
        #expect(saved.distance(to: 1) == 1)
        #expect(reads == [1, 2])
        #expect(saved.path(to: 2, in: graph)?.vertices == [0, 1, 2])
        #expect(saved.distance(to: 3) == nil)
        #expect(reads == [1, 2])
        reads.removeAll()
        #expect(graph.search(from: 0, using: dijkstra).map(\.currentVertex) == [0, 1, 2])
        #expect(reads == [1, 0, 2])
        let named = graph.search(from: 0, using: .uniformCostSearch(weight: weight).excluding([3])).settledPaths()
        #expect(named.distance(to: 2) == 2)
        #expect(graph.search(from: 0, using: dijkstra.stoppingAfterExpanding(1).skippingSettledDestinations()).map(\.currentVertex) == [0])
    }

    @Test func uniformCostSeedsOneFrontierAndSkipsCostsIntoSettledRoots() throws {
        let graph = InlineGraph(edges: [(0, 1), (3, 2), (2, 1), (1, 3), (1, 4), (4, 5)])
        var examined: [Int] = []
        var reads: [Int] = []
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            reads.append(edge.destination)
            return edge.source == 0 ? 9 : 1
        }
        let roots = [0, 3, 3]
        let strategy = DijkstraSearch(weight: weight).withinCost(3).skippingSettledDestinations()
        let visits = graph.search(fromAnyOf: roots, using: strategy.observing(.vertexExamined) { examined.append($0) })
        #expect(examined.isEmpty && reads.isEmpty)
        let saved = visits.settledPaths()
        #expect(saved.path(to: 4)?.vertices == [3, 2, 1, 4])
        #expect(saved.origin(of: 1) == 3)
        #expect(saved.distance(to: 5) == nil)
        #expect(!reads.contains(3))
        #expect(examined.count == 5 && Set(examined) == [0, 1, 2, 3, 4])
        #expect(visits.map(\.settledDistance) == [0, 0, 1, 2, 3])
        #expect(examined.count == 10)
        #expect(graph.shortestDistances(fromAnyOf: roots, using: strategy.stoppingAfterExpanding(0)).isEmpty)
        #expect(graph.shortestDistances(fromAnyOf: [], using: strategy).isEmpty)
        let forest = try #require(graph.searchForest(fromAnyOf: roots, using: .uniformCostSearch(weight: weight)))
        #expect(forest.tree(containing: 5)?.root == 3)
        #expect(forest.treeCount == 2)
    }

    @Test func weightedFrontiersAgreeWithAllSimpleRoutesFromTwoRoots() {
        // Each of six edges is absent, free or costs one. After leaving a root,
        // a simple route can only go directly to the target or via the other stop.
        let edges = [(0, 2), (0, 3), (1, 2), (1, 3), (2, 3), (3, 2)]
        for code in 0 ..< 729 {
            var graph = KeyedGraph<Int, Void, Int>()
            for vertex in 0 ..< 4 { graph[vertex] = () }
            var digits = code
            var costs = Array(repeating: Array(repeating: 3, count: 4), count: 4)
            for (source, target) in edges {
                let cost = digits % 3
                digits /= 3
                if cost == 2 { continue }
                costs[source][target] = cost
                graph.addEdge(from: source, to: target, value: cost)
            }
            let roots = [0, 1]
            var expected = [0: 0, 1: 0]
            for (target, other) in [(2, 3), (3, 2)] {
                let best = roots.map { min(costs[$0][target], costs[$0][other] + costs[other][target]) }.min()!
                if best < 3 { expected[target] = best }
            }
            let uniform = graph.shortestDistances(fromAnyOf: roots, using: .uniformCostSearch(weight: .nonnegative(.value)))
            let dijkstra = graph.shortestDistances(fromAnyOf: roots, using: .dijkstra(weight: .nonnegative(.value)))
            let dial = graph.shortestDistances(fromAnyOf: roots, using: .dial(maximumEdgeWeight: 1, weight: .value))
            let deque = graph.shortestDistances(fromAnyOf: roots, using: .zeroOneBFS(weight: .value))
            #expect([uniform, dijkstra, dial, deque].allSatisfy { $0 == expected }, "Graph \(code)")
        }
    }
#endif
