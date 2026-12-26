import Graphs
import Testing

/// Printing a graph or a path shows its vertices and edges, not its storage.
struct GraphDescriptionTests {
    private let roads = WeightedGraph<String, UInt> {
        ("A", "B", 4)
        ("A", "C", 9)
        ("B", "C", 2)
    }

    @Test func pathListsItsVertices() throws {
        let path = try #require(roads.shortestPath(from: "A", to: "C", using: .bfs()))
        #expect("\(path)" == "A → C")
        #expect("\(GraphPath(source: 1, destination: 3, vertices: [1, 2, 3], edges: ["x", "y"]))" == "1 → 2 → 3")
        #expect("\(GraphPath(source: 1, destination: 1, vertices: [1], edges: [String]()))" == "1")
        // A container uses the same text.
        #expect("\([path])" == "[A → C]")
    }

    @Test func edgeJoinsItsEndpoints() {
        #expect("\(SimpleEdge(source: "A", destination: "B"))" == "A → B")
        #expect("\(roads.edges())" == "[A → B, A → C, B → C]")
    }

    @Test func weightedGraphShowsItsWeights() {
        #expect("\(roads)" == "A → B (4), C (9)\nB → C (2)\nC")
    }

    @Test func voidEdgeValuesAreLeftOut() {
        var modules = KeyedGraph<String, Int, NoValue>()
        modules["App"] = 1
        modules["Core"] = 4
        modules.addEdge(from: "App", to: "Core", value: NoValue())
        #expect("\(modules)" == "App → Core\nCore")
    }

    @Test func inlineGraphListsEachRow() {
        var graph = InlineGraph(edges: [("A", "B"), ("A", "B"), ("B", "A")])
        graph.addVertex("Island")
        #expect("\(graph)" == "A → B, B\nB → A\nIsland")
    }

    @Test func emptyGraph() {
        #expect("\(InlineGraph<String, SimpleEdge<String>>())" == "(empty)")
        #expect("\(AdjacencyList())" == "(empty)")
    }

    @Test func storedGraphsNumberTheirDescriptors() {
        func fill(_ graph: some EdgeMutableGraph & VertexMutableGraph & EdgeListGraph) -> (text: String, edges: String) {
            var graph = graph
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: b)
            return ("\(graph)", "\(Array(graph.edges()))")
        }
        for result in [fill(AdjacencyList()), fill(AdjacencyMatrix())] {
            #expect(result.text == "v0 → v1\nv1 → v1")
            #expect(result.edges == "[e0, e1]")
        }
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            #expect(fill(AdjacencyList.with(edges: .csr())).edges == "[e0, e1]")
            #expect(fill(AdjacencyList.with(edges: .coo())).edges == "[e0, e1]")
        #endif
    }
}
