import Graphs
import Testing

struct AlgorithmGraphBindingTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func hierarchyStrategyAndCopiesUseCurrentEdgesAndWeights() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            enum Time: EdgeProperty { static let defaultValue = 1 as UInt }
            let empty = graph
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            let direct = try #require(graph.addEdge(from: a, to: c) { $0[Time.self] = 4 })
            let strategy = ContractionHierarchyShortestPath<AdjacencyList, UInt>(
                weight: .init { edge, graph in graph[edge][Time.self] }
            )
            #expect(graph.shortestPath(from: a, to: c, using: strategy)?.vertices == [a, b, c])
            let copy = strategy
            #expect(empty.shortestPath(from: a, to: c, using: copy) == nil)
            graph[direct][Time.self] = 1
            #expect(graph.shortestPath(from: a, to: c, using: strategy)?.edges == [direct])
        }
    #endif
}
