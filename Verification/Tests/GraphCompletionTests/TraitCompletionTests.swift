import CompletionTesting
import Graphs
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TraitCompletionTests {
    @Test func cliqueQueries() throws {
        let client = """
            typealias Network = InlineGraph<Int, SimpleEdge<Int>>
            func run(_ graph: Network, using strategy: some MaximalCliqueSequenceAlgorithm<Network>)
            """
        let direct = try completions(in: "\(client) { _ = strategy.1️⃣ }").map(\.name)
        #expect(direct.contains("maximalCliques(in:)"))
        #expect(direct.contains("cliques(in:)"))

        let graph = try completions(in: "\(client) { _ = graph.1️⃣ }").map(\.name)
        let queries = Set(graph).intersection(["cliques()", "cliques(using:)", "maximalCliques()", "maximalCliques(using:)"])
        #if FULL_COMPLETIONS
            #expect(queries.count == 4)
            let choices = try completions(in: "\(client) { _ = graph.maximalCliques(using: .1️⃣) }")
            #expect(choices.filter(\.isStaticMethod).map(\.name) == ["bronKerbosch()"])
        #else
            #expect(queries.isEmpty)
        #endif
    }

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

    #if FULL_COMPLETIONS
        @Test func outgoingCentrality() throws {
            let choices = try completions(in: """
            func rank<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.centrality(using: .1️⃣)
            }
            """).filter(\.isStaticMethod).map(\.name)
            #expect(choices.contains("eigenvector()"))
            #expect(choices.contains("eigenvector(maxIterations:tolerance:)"))

            func rank<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.centrality(using: .eigenvector())
                _ = graph.centrality(using: .eigenvector(maxIterations: 2, tolerance: 0))
            }
            rank(InlineGraph(edges: [(0, 1), (1, 0)]))
        }
    #endif

    @Test func paths() throws {
        try check("func test(_ graph: InlineGraph<Int, SimpleEdge<Int>>)")
        try check("func test(_ graph: WeightedGraph<Int, Int>)")
        try check("func test(_ graph: WeightedGraph<Int, UInt>)")
        try check("func test<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Int")
        try check("func test(_ graph: WeightedGraph<Int, UInt>)", on: "graph.filterEdges { _ in true }")
    }

    @Test func graphProducts() throws {
        func choices(_ expression: String, right: String = "IncidenceGraph") throws -> Set<String> {
            let client = """
            func test<L: IncidenceGraph, R: \(right)>(_ left: L, _ right: R)
            where L.VertexDescriptor == Int, R.VertexDescriptor == String {
                _ = \(expression)
            }
            """
            return Set(try completions(in: client).filter { $0.module == "Graphs" }.map(\.baseName))
        }

        let graph = try choices("left.1️⃣")
        #expect(graph.isDisjoint(with: ["cartesianProduct", "tensorProduct", "strongProduct", "lexicographicProduct"]))
        #if CORE_COMPLETIONS
            #expect(!graph.contains("products"))
        #else
            #expect(graph.contains("products"))
            let expression = "left.products(with: right).1️⃣"
            let basic: Set<String> = ["cartesian", "strong", "tensor"]
            #expect(try choices(expression) == basic)
            #expect(try choices(expression, right: "IncidenceGraph & VertexListGraph") == basic.union(["lexicographic"]))
        #endif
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
