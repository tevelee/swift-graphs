import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct BoundedOperationCountTests {
        // The goal is final on extraction from either bounded frontier.
        // One self-loop is enough to observe needless relaxation at the source.
        @Test(arguments: [1, 2, 128], [false, true])
        func stopBeforeReadingGoalCosts(size: Int, binary: Bool) {
            let graph = CountedGraph(vertices: 1, arcs: Array(repeating: (0, 0), count: size))
            let weight = graph.weight { _ in 0 }
            let strategy: DialShortestDistances<CountedGraph> = binary ? .zeroOneBFS(weight: weight) : .dial(maximumEdgeWeight: 2, weight: weight)
            #expect(graph.shortestDistance(from: 0, to: 0, using: strategy) == 0)
            #expect(graph.shortestPath(from: 0, to: 0, using: strategy)?.vertices == [0])
            #expect(graph.rows.isEmpty)
            #expect(graph.costs.isEmpty)
        }

        @Test(arguments: [false, true])
        func finishObservedVisitsAndKeepZeroCostImprovements(binary: Bool) {
            let graph = CountedGraph(vertices: 4, arcs: [(0, 1), (0, 2), (2, 1), (1, 3)])
            let weight = graph.weight { $0 == 0 ? 1 : 0 }
            let strategy: DialShortestDistances<CountedGraph> = binary ? .zeroOneBFS(weight: weight) : .dial(maximumEdgeWeight: 2, weight: weight)
            var goals: [Int] = []
            let path = graph.shortestPath(
                from: 0,
                until: {
                    goals.append($0)
                    return $0 == 1
                },
                using: strategy
            )
            #expect(path?.edges == [1, 2])
            #expect(goals == [0, 2, 1])
            #expect(graph.costs == [0, 1, 2])
            var seen: [Int] = []
            let observed = strategy.observing(.vertexExamined) { seen.append($0) }
            #expect(graph.shortestDistance(from: 0, to: 1, using: observed) == 0)
            #expect(seen == [0, 2, 1])
            #expect(graph.costs.suffix(4) == [0, 1, 2, 3])
        }
    }
#endif
