import Graphs
import Testing

struct OperationLabelsTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func searchesAndRoutesUseWeight() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            let visits = graph.search(from: a, using: .dijkstra(weight: .unit))
            let last = try #require(Array(visits).last)
            #expect(last.distance(to: b) == last.distance(of: b))
            #expect(Array(graph.search(from: a, using: .uniformCostSearch(weight: .unit))).count == 2)
            #expect(Array(graph.search(from: a, using: .aStar(weight: .unit, heuristic: .uniform(0)))).count == 2)
            let custom = graph.search(from: a, using: .aStar(weight: .unit, heuristic: .uniform(0), calculateTotalCost: +))
            #expect(Array(custom).count == 2)
            let paths = graph.shortestPathsForAllPairs(using: .johnson(weight: .uniform(2)))
            #expect(paths.path(from: a, to: b, in: graph)?.vertices == [a, b])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func maximumFlowStrategiesUseCapacity() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(graph.maximumFlow(from: a, to: b, using: .dinic(capacity: .uniform(3))).flowValue == 3)
            #expect(graph.maximumFlow(from: a, to: b, using: .edmondsKarp(capacity: .uniform(3))).flowValue == 3)
            #expect(graph.maximumFlow(from: a, to: b, using: .fordFulkerson(capacity: .uniform(3))).flowValue == 3)

            typealias Vertex = AdjacencyList.VertexDescriptor
            typealias Edge = AdjacencyList.EdgeDescriptor
            func solve(using strategy: some MinimumCostFlowAlgorithm<AdjacencyList, Int>) -> MinimumCostFlowResult<Vertex, Edge, Int> {
                graph.minimumCostFlow(from: a, to: b, using: strategy)
            }
            let result = solve(using: .successiveShortestPaths(capacity: .uniform(3), unitCost: .uniform(2)))
            #expect(result.flowValue == 3)
        }
    #endif
}
