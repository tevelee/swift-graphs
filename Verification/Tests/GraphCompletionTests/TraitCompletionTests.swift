import CompletionTesting
import Graphs
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TraitCompletionTests {
    private func check(_ declaration: String, on graph: String = "graph") throws {
        let source = "\(declaration) { _ = \(graph).shortestPath(from: 0, to: 1, using: .1️⃣) }"
        let choices = try completions(in: source).filter(\.isStaticMethod).map(\.baseName)
        #expect(choices.contains("bfs"))
        #expect(!choices.contains("prim"))
        #expect(!choices.contains("kruskal"))
        #if CORE_COMPLETIONS
            #expect(!choices.contains("dijkstra"))
        #else
            #expect(choices.contains("dijkstra"))
        #endif
    }

    @Test func paths() throws {
        try check("func test(_ graph: InlineGraph<Int, SimpleEdge<Int>>)")
        try check("func test(_ graph: WeightedGraph<Int, Int>)")
        try check("func test(_ graph: WeightedGraph<Int, UInt>)")
        try check("func test<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Int")
        try check("func test(_ graph: WeightedGraph<Int, UInt>)", on: "graph.filterEdges { _ in true }")
    }

    @Test func modifiers() throws {
        func observe<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> Bool where G.VertexDescriptor == Int {
            var receivedEvent = false
            _ = graph.shortestPath(from: 0, to: 1, using: .bfs().observing { _ in receivedEvent = true })
            return receivedEvent
        }
        #expect(observe(InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1)])))

        let choices = try completions(in: """
        func test<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
            _ = graph.shortestPath(from: 0, to: 1, using: .bfs().1️⃣)
        }
        """).map(\.baseName)
        #expect(choices.contains("observing"))
        #expect(!choices.contains("prim"))
    }

    @Test func edgeListPlanarity() throws {
        let client = "func test<G: IncidenceGraph & EdgeListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
        let members = try completions(in: "\(client) { _ = graph.1️⃣ }").map(\.name)
        #expect(members.contains("isPlanar(using:)"))
        #expect(!members.contains("planarEmbedding()"))
        #expect(!members.contains("planarDrawing()"))
        let strategies = try completions(in: "\(client) { _ = graph.isPlanar(using: .1️⃣) }").filter(\.isStaticMethod).map(\.baseName)
        #if CORE_COMPLETIONS
            #expect(!members.contains("isPlanar()"))
            #expect(!strategies.contains("leftRight"))
            #expect(!strategies.contains("eulerFormula"))
        #else
            #expect(members.contains("isPlanar()"))
            #expect(strategies.contains("leftRight"))
            #expect(strategies.contains("eulerFormula"))

            func check<G: IncidenceGraph & EdgeListGraph>(_ graph: G) -> Bool where G.VertexDescriptor: Hashable {
                graph.isPlanar() && graph.isPlanar(using: .leftRight()) && graph.isPlanar(using: .eulerFormula())
            }
            #expect(check(InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1)])))
        #endif
    }
}
