import Graphs
import Testing

/// Printing a view shows the graph it presents, not the graph and closures behind it.
struct ViewDescriptionTests {
    private let roads = WeightedGraph<String, UInt>(vertices: ["Island"]) {
        ("A", "B", 4)
        ("B", "C", 2)
    }
    private let same = "Island\nA → B (4)\nB → C (2)\nC"

    @Test func viewsShowTheirOwnEdges() {
        #expect("\(roads.reversed())" == "Island\nA\nB → A (4)\nC → B (2)")
        #expect("\(roads.undirected())" == "Island\nA → B (4)\nB → C (2), A (4)\nC → B (2)")
        #expect("\(roads.filterVertices { $0 != "C" })" == "Island\nA → B (4)\nB")
        #expect("\(roads.filterEdges { roads[$0] < 3 })" == "Island\nA\nB → C (2)\nC")
        #expect("\(roads.filterVertices { _ in false })" == "(empty)")
        #expect("\(roads.induced(by: ["B", "C"]))" == "B → C (2)\nC")
    }

    @Test func viewsCompose() {
        #expect("\(roads.filterVertices { $0 != "Island" }.reversed())" == "A\nB → A (4)\nC → B (2)")
    }

    @Test func wrappersShowTheGraphTheyWrap() throws {
        #expect("\(roads.memoized())" == same)
        #expect("\(roads.indexingIncomingEdges())" == same)
        #expect("\(try #require(roads.bipartiteView()))" == same)
        #expect("\(roads.withEdgeProperty { _, _ in 1 } as ComputedEdgePropertyGraph<WeightedGraph<String, UInt>, Toll>)" == same)
        #expect("\(roads.orderingOutgoingEdges { roads[$0] > roads[$1] })" == same)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test func derivedGraphsListTheirRows() {
            #expect("\(roads.complement())" == "Island → A, B, C\nA → Island, C\nB → Island, A\nC → Island, A, B")
            let links = InlineGraph(edges: [("A", "B")])
            let steps = InlineGraph(edges: [(1, 2)])
            #expect("\(links.products(with: steps).cartesian())" == "(A, 1) → (B, 1), (A, 2)\n(A, 2) → (B, 2)\n(B, 1) → (B, 2)\n(B, 2)")
        }
    #endif

    @Test func rootedTreesListTheirRows() throws {
        let tree = try #require(roads.filterVertices { $0 != "Island" }.rooted(at: "A"))
        #expect("\(tree)" == "A → B (4)\nB → C (2)\nC")
    }

    @Test func graphsWithoutEdgeValuesListTheirRows() {
        let links = InlineGraph(edges: [("A", "B"), ("A", "C")])
        #expect("\(links.filterVertices { $0 != "B" })" == "A → C\nC")
        var modules = KeyedGraph<String, Int, NoValue>()
        modules["App"] = 1
        modules["Core"] = 4
        modules.addEdge(from: "App", to: "Core", value: NoValue())
        #expect("\(modules.reversed())" == "App\nCore → App")
    }

    private enum Toll: EdgeProperty { static let defaultValue = 0 }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func acyclicViewKeepsTheRows() throws {
            #expect("\(try #require(roads.acyclicView()))" == same)
        }
    #endif
}
