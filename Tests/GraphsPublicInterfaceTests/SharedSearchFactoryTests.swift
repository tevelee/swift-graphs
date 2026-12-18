import Graphs
import Testing

struct SharedSearchFactoryTests {
    private typealias Network = WeightedGraph<Int, UInt>
    private let graph = Network {
        (0, 1, 5)
        (0, 2, 1)
        (2, 1, 2)
    }

    @Test func fewestHops() {
        #expect(graph.shortestPath(from: 0, to: 1, using: .bfs())?.vertices == [0, 1])
        #expect(graph.shortestDistance(from: 0, to: 1, using: .bfs()) == 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func lowestCost() {
            #expect(graph.shortestPath(from: 0, to: 1, using: .dijkstra(weight: .value))?.vertices == [0, 2, 1])
            #expect(graph.shortestDistance(from: 0, to: 1, using: .dijkstra(weight: .value)) == 3)
            #expect(graph.shortestPath(from: 0, to: 1, using: .uniformCostSearch(weight: .value))?.vertices == [0, 2, 1])
            #expect(graph.shortestDistance(from: 0, to: 1, using: .uniformCostSearch(weight: .value)) == 3)
            #expect(graph.shortestPath(from: 0, to: 1, using: .aStar(weight: .value, heuristic: .uniform(0)))?.vertices == [0, 2, 1])
            #expect(graph.shortestDistance(from: 0, to: 1, using: .aStar(weight: .value, heuristic: .uniform(0))) == 3)
            #expect(
                graph.shortestPath(from: 0, to: 1, using: .aStar(weight: .value, heuristic: .uniform(UInt.zero), calculateTotalCost: +))?.vertices == [0, 2, 1]
            )
            #expect(graph.shortestDistance(from: 0, to: 1, using: .aStar(weight: .value, heuristic: .uniform(UInt.zero), calculateTotalCost: +)) == 3)
            #expect(graph.shortestPath(from: 0, to: 1, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))?.vertices == [0, 1])
            #expect(graph.shortestDistance(from: 0, to: 1, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1))) == 1)
            #expect(graph.shortestPath(from: 0, to: 1, using: .zeroOneBFS(weight: .uniform(1)))?.vertices == [0, 1])
            #expect(graph.shortestDistance(from: 0, to: 1, using: .zeroOneBFS(weight: .uniform(1))) == 1)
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
            compare(BellmanFordShortestPath<WeightedGraph<Int, Int>, Int>(weight: .value))
            compare(SPFAShortestPath<WeightedGraph<Int, Int>, Int>(weight: .value))
        }
    #endif
}
