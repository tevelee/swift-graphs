import Graphs
import Testing

@Test func customDFSOrderEmitsVerticesDuringTraversalAndSearch() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let order = DepthFirstOrder<InlineGraph<Int, SimpleEdge<Int>>> { _, emit in
        .init { event in
            if case .vertexFinished(let vertex) = event, vertex != 1 { emit(vertex) }
        }
    }
    #expect(graph.traverse(from: 0, using: .dfs(order: order)).vertices == [2, 0])
    let search = graph.search(from: 0, using: .dfs(order: order))
    #expect(Array(search) == [2, 0])
    #expect(Array(search) == [2, 0])
}
