import CompletionTesting
import Graphs
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TraitCompletionTests {
    #if !CORE_COMPLETIONS
        @Test func strongComponentStrategiesOnOutgoingGraphs() throws {
            let declaration = "func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
            for operation in ["stronglyConnectedComponents", "condensation"] {
                let menu = try completions(in: "\(declaration) { _ = graph.\(operation)(using: .1️⃣) }")
                #expect(Set(menu.filter(\.isStaticMethod).map(\.name)) == ["kosaraju()", "tarjan()"])
            }
            func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.stronglyConnectedComponents(using: .kosaraju())
                _ = graph.stronglyConnectedComponents(using: .tarjan())
                _ = graph.condensation(using: .kosaraju())
                _ = graph.condensation(using: .tarjan())
            }
            use(InlineGraph(edges: [(0, 1), (1, 0)]))
        }
    #endif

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
}
