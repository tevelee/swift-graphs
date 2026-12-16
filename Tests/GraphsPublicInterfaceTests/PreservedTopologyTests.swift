import Graphs
import Testing

struct PreservedTopologyTests {
    private enum Fee: EdgeProperty { static let defaultValue = 0 }
    private enum Label: VertexProperty { static let defaultValue = "" }

    @Test func viewsPreserveExplicitSidesAndLookupWithoutEvaluatingProperties() throws {
        var roads = KeyedGraph<String, Int, Int>()
        roads["A"] = 1
        roads["B"] = 2
        roads["C"] = 3
        let first = roads.addEdge(from: "A", to: "B", value: 4)
        roads.addEdge(from: "A", to: "B", value: 5)
        let base = try #require(roads.bipartiteView { $0 == "B" ? .left : .right })
        var reads = 0
        let labeled = base.withVertexProperty(for: Label.self) { vertex, _ in
            reads += 1
            return vertex
        }
        let priced = labeled.withEdgeProperty(for: Fee.self) { _, _ in
            reads += 1
            return 7
        }
        func check<G: BipartiteGraph & AdjacencyGraph & EdgeLookupGraph>(_ graph: G)
        where G.VertexDescriptor == String, G.EdgeDescriptor == KeyedEdge<String> {
            #expect(Array(graph.leftPartition()) == ["B"])
            #expect(Array(graph.rightPartition()) == ["A", "C"])
            #expect(graph.partition(of: "C") == .right)
            #expect(graph.partition(of: "missing") == nil)
            #expect(Array(graph.adjacentVertices(of: "B")) == Array(roads.adjacentVertices(of: "B")))
            #expect(graph.edge(from: "A", to: "B") == first)
            #expect(graph.edge(from: "B", to: "A") == nil)
        }
        check(labeled)
        check(priced)
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            check(try #require(priced.acyclicView()))
        #endif
        let both = priced.undirected()
        #expect(Array(both.leftPartition()) == ["B"])
        #expect(Array(both.rightPartition()) == ["A", "C"])
        #expect(both.partition(of: "C") == .right)
        #expect(reads == 0)
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            let matching = both.maximumMatching()
            #expect(matching.partner(of: "B") == "A")
            #expect(matching.unmatchedRightVertices == ["C"])
            #expect(matching.matchingEdges.first?.base == first)
        #endif
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func inorderKeepsTheEmptyLeftPositionAcrossViews() throws {
            var graph = StorageBackedAdjacencyList(edgeStorage: BinaryEdgeStore())
            let root = graph.addVertex()
            let right = graph.addVertex()
            graph.setRightNeighbor(of: root, to: right)
            let labeled = graph.withVertexProperty(for: Label.self) { _, _ in "" }.withEdgeProperty(for: Fee.self) { _, _ in 5 }
            let view = try #require(labeled.memoized().bipartiteView())
            #expect(view.leftNeighbor(of: root) == nil)
            #expect(view.rightNeighbor(of: root) == right)
            #expect(view.traverse(from: root, using: .dfs(order: .inorder)).vertices == [root, right])
            #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                let ordered = try #require(view.acyclicView())
                #expect(ordered.traverse(from: root, using: .dfs(order: .inorder)).vertices == [root, right])
            #endif
        }
    #endif
}
