import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct AStarOperationCountTests {
        // Regression budget for stable callbacks. Each successful offer needs
        // one priority. Removing an entry should reuse that calculation.
        @Test(arguments: [0, 1, 16, 128])
        func extractionReusesQueuedPriorities(size: Int) {
            let graph = CountedGraph(vertices: size == 0 ? 1 : 2, arcs: Array(repeating: (0, 1), count: size))
            let estimates = CountedMap<UInt>(0)
            let heuristic = Heuristic<CountedGraph, UInt> { vertex, _ in estimates[vertex] }
            var priorities = 0
            let visits = graph.search(
                from: 0,
                using: .aStar(
                    weight: graph.weight { UInt(size - $0) },
                    heuristic: heuristic,
                    calculateTotalCost: { cost, estimate in
                        priorities += 1
                        return cost + estimate
                    }
                )
            )
            #expect(estimates.reads.isEmpty)
            let distances = visits.map { $0.currentDistance() }
            #expect(distances == (size == 0 ? [0] : [0, 1]))
            #expect(priorities <= 1 + size)
            #expect(estimates.reads.count <= 1 + size)
            #expect(graph.costs.count == size)
        }

        @Test func cheaperRouteReopensAnExtractedVertex() {
            // Admissible but inconsistent at 2 -> 1. Vertex 1 is expanded at
            // cost 3, then again at cost 2. Vertex 3 has a stale offer at 6.
            let graph = CountedGraph(vertices: 4, arcs: [(0, 1), (0, 2), (2, 1), (1, 3)])
            let weight = graph.weight { [UInt(3), 1, 1, 3][$0] }
            var estimates = 0
            let heuristic = Heuristic<CountedGraph, UInt> { vertex, _ in
                estimates += 1
                return vertex == 2 ? 3 : 0
            }
            let visits = Array(graph.search(from: 0, using: .aStar(weight: weight, heuristic: heuristic)))
            #expect(visits.map(\.currentVertex) == [0, 1, 2, 1, 3])
            #expect(visits.map { $0.currentDistance() } == [0, 3, 1, 2, 5])
            #expect(estimates <= 6)
        }
    }
#endif
