import Graphs
import Testing

struct GraphConceptExamplesTests {
    @Test func cyclesAndComponents() {
        var graph = AdjacencyList()
        let sink = graph.addVertex()
        let source = graph.addVertex()
        graph.addEdge(from: source, to: sink)
        #expect(!graph.isCyclic())
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(graph.connectedComponents().componentCount == 1)
            #expect(graph.topologicalSort().sortedVertices == [source, sink])
        #endif
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func negativeEdgeExamples() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            let weight = CostDefinition<AdjacencyList, Int>.uniform(-1)
            let point = graph.shortestPath(from: a, to: b, using: .bellmanFord(weight: weight))
            let paths = graph.shortestPaths(from: a, using: .spfa(weight: weight))
            #expect(point?.vertices == [a, b])
            #expect(paths.path(to: b, in: graph)?.vertices == [a, b])
        }
    #endif
}
