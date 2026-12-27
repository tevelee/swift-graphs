import Graphs
import Testing

struct ZeroSearchBudgetTests {
    private final class Vertex: Hashable {
        var hashes = 0

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hashes += 1
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @Test func zeroLimitsSkipSourceLabels() {
        let start = Vertex()
        let end = Vertex()
        let graph = InlineGraph(edges: [(start, end)])
        start.hashes = 0

        func check(_ visits: some Sequence) {
            #expect(Array(visits).isEmpty)
            #expect(start.hashes == 0)
            start.hashes = 0
        }

        check(graph.search(from: start, using: .bfs().stoppingAfterDiscovering(0)))
        check(graph.search(from: start, using: .bfs().stoppingAfterExpanding(0)))
        check(graph.search(from: start, using: .dfs().stoppingAfterExpanding(0)))
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            check(graph.search(from: start, using: .dijkstra(weight: .unit).stoppingAfterExpanding(0)))
            check(graph.search(from: start, using: .uniformCostSearch(weight: .unit).stoppingAfterExpanding(0)))
            check(graph.search(from: start, using: .aStar(weight: .unit, heuristic: .uniform(0)).stoppingAfterExpanding(0)))
            let paths = graph.allShortestPaths(
                from: start,
                to: end,
                using: .dijkstra(weight: .unit).stoppingAfterExpanding(0).recordingAllPredecessors()
            )
            #expect(paths.isEmpty && start.hashes == 0)
        #endif
    }

    @Test func isolatedSourceNeedsOneExpansionToComplete() {
        let graph = InlineGraph<Int, SimpleEdge<Int>>(vertices: [0], edges: [])
        for limit in 0 ... 1 {
            let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().stoppingAfterExpanding(limit)
            var hops: [Int: Int] = [:]
            let complete = graph.shortestDistances(from: 0, storingIn: &hops.propertyMap, using: bfs)
            #expect(complete == (limit == 1))
            #expect(graph.shortestPaths(from: 0, using: bfs).isComplete == complete)
            #expect(hops == (complete ? [0: 0] : [:]))

            #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                let uniform = UniformCostSearch<InlineGraph<Int, SimpleEdge<Int>>, UInt>(weight: .unit).stoppingAfterExpanding(limit)
                var costs: [Int: UInt] = [:]
                let finished = graph.shortestDistances(from: 0, storingIn: &costs.propertyMap, using: uniform)
                #expect(finished == complete)
                #expect(graph.shortestPaths(from: 0, using: uniform).isComplete == complete)
                #expect(costs == (complete ? [0: 0] : [:]))
            #endif
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func zeroExpansionsSkipTheSourceHeuristicAndPriority() {
            let graph = InlineGraph(edges: [(0, 1)])
            var estimates: [Int] = []
            var priorities: [UInt] = []
            let strategy = AStar<InlineGraph<Int, SimpleEdge<Int>>, UInt, UInt, UInt>(
                weight: .unit,
                heuristic: .init { vertex, _ in
                    estimates.append(vertex)
                    return 0
                },
                calculateTotalCost: { cost, estimate in
                    priorities.append(cost)
                    return cost + estimate
                }
            )
            let empty = strategy.stoppingAfterExpanding(0).stoppingAfterExpanding(1)
            let visits = graph.search(from: 0, using: empty)
            #expect(Array(visits).isEmpty)
            #expect(Array(visits).isEmpty)
            #expect(graph.shortestPath(from: 0, to: 0, using: empty) == nil)
            #expect(graph.shortestDistance(from: 0, to: 1, using: empty) == nil)
            #expect(estimates.isEmpty && priorities.isEmpty)

            // A zero cost limit still permits examination of the source.
            #expect(graph.shortestDistance(from: 0, to: 0, using: strategy.withinCost(0)) == 0)
            #expect(estimates == [0] && priorities == [0])
        }
    #endif
}
