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
            let distances = Array(visits.map { $0.currentDistance() })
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

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension AStarOperationCountTests {
        @Test(arguments: [1, 2, 128])
        func oneShotGoalDoesNotGenerateSuccessors(size: Int) {
            let arcs = Array(repeating: (0, 0), count: size)
            let graph = CountedGraph(vertices: 1, arcs: arcs)
            let weight = graph.weight { _ in UInt(1) }
            #expect(graph.shortestDistance(from: 0, to: 0, using: .aStar(weight: weight, heuristic: .uniform(0))) == 0)
            #expect(graph.rows.isEmpty && graph.costs.isEmpty)
        }

        @Test func goalCheckRespectsExpansionBudgetAndObservers() {
            let graph = GraphFamily.chain.make(size: 3).graph
            let weight = graph.weight { _ in UInt(1) }
            let search = AStar(weight: weight, heuristic: .uniform(UInt(0)), calculateTotalCost: +)
            #expect(graph.shortestPath(from: 0, to: 1, using: search.stoppingAfterExpanding(1)) == nil)
            #expect(graph.rows == [0])
            var tested: [Int] = []
            let path = graph.shortestPath(
                from: 0,
                until: {
                    tested.append($0)
                    return $0 == 1
                },
                using: search.stoppingAfterExpanding(2)
            )
            #expect(path?.edges == [0])
            #expect(tested == [0, 1])
            #expect(graph.costs == [0, 0])
            var finished: [Int] = []
            let observed = search.observing { event in
                if case .vertexFinished(let vertex) = event { finished.append(vertex) }
            }
            #expect(graph.shortestDistance(from: 0, to: 1, using: observed) == 1)
            #expect(finished == [0, 1])
            #expect(graph.costs.suffix(2) == [0, 1])
        }
    }
#endif
