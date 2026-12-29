import Graphs
import Testing

struct SharedSearchFactoryTests {
    private typealias Network = WeightedGraph<Int, UInt>
    private let graph = Network {
        (0, 1, 5)
        (0, 2, 1)
        (2, 1, 2)
    }

    private func check<A: ShortestPathAlgorithm<Network> & ShortestDistanceAlgorithm>(
        _ strategy: A,
        vertices: [Int],
        distance: A.Distance
    ) where A.Distance: Equatable {
        #expect(graph.shortestPath(from: 0, to: 1, using: strategy)?.vertices == vertices)
        #expect(graph.shortestDistance(from: 0, to: 1, using: strategy) == distance)
    }

    @Test func fewestHops() {
        check(.bfs(), vertices: [0, 1], distance: 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func lowestCost() {
            check(.dijkstra(weight: .value), vertices: [0, 2, 1], distance: 3)
            check(.uniformCostSearch(weight: .value), vertices: [0, 2, 1], distance: 3)
            check(.aStar(weight: .value, heuristic: .uniform(0)), vertices: [0, 2, 1], distance: 3)
            check(.aStar(weight: .value, heuristic: .uniform(UInt.zero), calculateTotalCost: +), vertices: [0, 2, 1], distance: 3)
            check(.dial(maximumEdgeWeight: 1, weight: .uniform(1)), vertices: [0, 1], distance: 1)
            check(.zeroOneBFS(weight: .uniform(1)), vertices: [0, 1], distance: 1)
        }

        @Test func storedWeightsSelectOneAStarFactory() {
            typealias Strategy = AStar<Network, UInt, UInt, UInt>
            let stored: Strategy = .aStar(heuristic: .uniform(0))
            let scored: Strategy = .aStar(heuristic: .uniform(0), calculateTotalCost: +)

            func compare<A: SearchAlgorithm<Network> & ShortestPathAlgorithm & ShortestDistanceAlgorithm>(_ strategy: A)
            where A.Distance == UInt {
                check(strategy, vertices: [0, 2, 1], distance: 3)
            }

            compare(stored)
            compare(scored)
            compare(.aStar(heuristic: .uniform(UInt.zero)))
            compare(.aStar(heuristic: .uniform(UInt.zero), calculateTotalCost: +))
        }

        @Test func customAStarScoreWithTraversalRuleAndGoal() {
            let path = graph.shortestPath(
                from: 0,
                using: .aStar(heuristic: .uniform(UInt(0)), calculateTotalCost: +)
                    .allowingTraversal { from, to in from != to }
                    .until { $0 == 1 }
            )
            let distance = graph.shortestDistance(
                from: 0,
                using: .aStar(weight: .value, heuristic: .uniform(UInt(0)), calculateTotalCost: +)
                    .allowingTraversal { from, to in from != to }
                    .until { $0 == 1 }
            )
            #expect(path?.vertices == [0, 2, 1])
            #expect(distance == 3)
        }

        @Test func signedCostsUseFinalLabels() {
            let network = WeightedGraph<Int, Int> {
                (0, 1, 1)
                (0, 2, 3)
                (2, 1, -4)
            }
            func compare<A: ShortestDistanceAlgorithm<WeightedGraph<Int, Int>, Int> & ShortestDistancesAlgorithm>(_ strategy: A) {
                let distance = network.shortestDistance(from: 0, to: 1, using: strategy)
                #expect(distance == -1)
                #expect(network.shortestDistances(from: 0, using: strategy)[1] == distance)
            }
            compare(.bellmanFord(weight: .value))
            compare(.spfa(weight: .value))
        }
    #endif
}
