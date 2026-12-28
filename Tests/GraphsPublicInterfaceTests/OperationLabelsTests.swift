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
            #expect(last.distance(to: b) == .finite(1))
            #expect(Array(graph.search(from: a, using: .uniformCostSearch(weight: .unit))).count == 2)
            #expect(Array(graph.search(from: a, using: .aStar(weight: .unit, heuristic: .uniform(0)))).count == 2)
            let custom = graph.search(from: a, using: .aStar(weight: .unit, heuristic: .uniform(0), calculateTotalCost: +))
            #expect(Array(custom).count == 2)
            let paths = graph.shortestPathsForAllPairs(using: .johnson(weight: .uniform(2)))
            #expect(paths.path(from: a, to: b, in: graph)?.vertices == [a, b])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func selectingFlowEndpointsDoesNoWorkAndReusesNoResidualCapacity() {
            var reads = 0
            let graph = InlineGraph(edges: [(0, 1), (1, 2)]).filterEdges { _ in
                reads += 1
                return true
            }
            let transfer = graph.flow(from: 0, to: 2)
            #expect(reads == 0)
            #expect(transfer.maximum(capacity: .uniform(3)).flowValue == 3)
            #expect(reads > 0)
            let shipment = transfer.minimumCost(capacity: .uniform(2), unitCost: .uniform(4), demand: 1)
            #expect(shipment.flowValue == 1 && shipment.totalCost == 8)
            #expect(transfer.maximum(capacity: .uniform(5)).flowValue == 5)
        }

        @Test func maximumFlowStrategiesUseCapacity() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            #expect(graph.flow(from: a, to: b).maximum(using: .dinic(capacity: .uniform(3))).flowValue == 3)
            #expect(graph.flow(from: a, to: b).maximum(using: .edmondsKarp(capacity: .uniform(3))).flowValue == 3)
            #expect(graph.flow(from: a, to: b).maximum(using: .fordFulkerson(capacity: .uniform(3))).flowValue == 3)

            typealias Vertex = AdjacencyList.VertexDescriptor
            typealias Edge = AdjacencyList.EdgeDescriptor
            func solve(using strategy: some MinimumCostFlowAlgorithm<AdjacencyList, Int>) -> MinimumCostFlowResult<Vertex, Edge, Int> {
                graph.flow(from: a, to: b).minimumCost(using: strategy)
            }
            let result = solve(using: .successiveShortestPaths(capacity: .uniform(3), unitCost: .uniform(2)))
            #expect(result.flowValue == 3)
        }
    #endif
}
