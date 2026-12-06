import Graphs
import Testing

struct LazyGraphTests {
    @Test func incidenceGraph() {
        let graph = LazyIncidenceGraph { vertex in
            vertex == "root" ? ["a", "b", "c"] : []
        }
        #expect(graph.traverse(from: "root", using: .bfs()).vertices == ["root", "a", "b", "c"])
    }

    @Test func vertexListKeepsEdgesLazy() {
        struct Move: EdgeProtocol {
            let source: Int
            let destination: Int
            let cost: Int
        }

        var queries: [Int] = []
        let graph = LazyIncidenceGraph(edges: { (vertex: Int) -> [Move] in
            queries.append(vertex)
            return vertex == 4 ? [Move(source: 4, destination: 5, cost: 7)] : []
        }).withVertices(3 ..< 6)

        let vertices: Range<Int> = graph.vertices()
        #expect(vertices == 3 ..< 6)
        #expect(graph.vertexCount == 3)
        #expect(queries.isEmpty)

        let edges = graph.outgoingEdges(of: 4)
        #expect(edges.map(\.cost) == [7])
        #expect(edges.compactMap(graph.source(of:)) == [4])
        #expect(edges.compactMap(graph.destination(of:)) == [5])
        #expect(queries == [4])
        #expect(graph.outDegree(of: 4) == 1)
        #expect(queries == [4, 4])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func topologicalSortIncludesIsolatedVertices() {
            let graph = LazyIncidenceGraph(neighbors: { (task: String) in
                task == "compile" ? ["link"] : []
            }).withVertices(["link", "lint", "compile"])

            let result = graph.topologicalSort()
            #expect(result.isValid)
            #expect(result.sortedVertices.sorted() == ["compile", "link", "lint"])
            #expect(result.sortedVertices.filter { $0 != "lint" } == ["compile", "link"])
        }
    #endif
}
