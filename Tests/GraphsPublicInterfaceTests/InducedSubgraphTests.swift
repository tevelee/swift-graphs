import Graphs
import Testing

struct InducedSubgraphTests {
    private enum Name: VertexProperty { static let defaultValue = "" }
    private enum Capacity: EdgeProperty { static let defaultValue = 0 }

    @Test func firstOccurrencesSurviveNestedSelectionsButExcludedVerticesCannotReturn() {
        let graph = WeightedGraph<Int, Int>(vertices: [4, 3]) {
            (1, 2, 1)
            (2, 3, 2)
            (2, 2, 3)
        }
        let visible = graph.filterVertices { $0 != 1 }
        let sub = visible.induced(by: [4, 2, 2, 1, 0, 3, 4])
        #expect(sub.vertices() == [4, 2, 3])
        #expect(sub.vertexCount == 3)
        #expect(sub.contains(vertex: 4))
        #expect(!sub.contains(vertex: 1))
        #expect(sub.outDegree(of: 4) == 0)
        #expect(sub.inDegree(of: 2) == 1)
        #expect(sub.outDegree(of: 2) == 2)
        let nested = sub.induced(by: [3, 2, 1])
        #expect(nested.vertices() == [3, 2])
        #expect(nested.edges().map { nested[$0] } == [2, 3])
        #expect(nested.induced(by: []).vertexCount == 0)
        let repeated = InlineGraph(edges: [(0, 1), (0, 1), (1, 2)]).induced(by: [0, 1])
        #expect(repeated.outDegree(of: 0) == 2)
        #expect(repeated.edgeCount == 2)
    }

    @Test func integerWindowBuildsAndEnumeratesWithoutRequestingRows() {
        var reads: [Int] = []
        let integers = LazyIncidenceGraph { (n: Int) in
            reads.append(n)
            return [n + 1, n + 2]
        }
        var input = [2, 0, 1, 2].makeIterator()
        let window = integers.induced(by: AnySequence { AnyIterator { input.next() } })
        let edges = window.edges()
        let cut = window.edgesLeaving()
        #expect(window.vertices() == [2, 0, 1])
        #expect(reads.isEmpty)
        #expect(Array(edges.prefix(1)) == [SimpleEdge(source: 0, destination: 1)])
        #expect(reads == [2, 0])
        #expect(edges.map(\.source) == [0, 0, 1])
        #expect(edges.map(\.destination) == [1, 2, 2])
        #expect(window.edgeCount == 3)
        #expect(cut.map(\.destination) == [3, 4, 3])
        #expect(cut.compactMap(window.destination).isEmpty)
        #expect(cut.compactMap(window.source).isEmpty)
    }

    @Test func cutsUseOriginalDescriptorsAndRespectOrientation() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 0, 2)
            (1, 2, 3)
            (1, 1, 4)
            (1, 2, 5)
            (2, 3, 6)
        }
        let sub = graph.induced(by: [1])
        #expect(sub.edges().map { sub[$0] } == [4])
        let departures = sub.edgesLeaving().map { graph[$0] }
        let arrivals = sub.edgesEntering().map { graph[$0] }
        #expect(departures == [2, 3, 5])
        #expect(arrivals == [1])
        let opposite = graph.reversed().induced(by: [1])
        #expect(opposite.edgesLeaving().map { graph[$0] } == arrivals)
        #expect(opposite.edgesEntering().map { graph[$0] } == departures)
        let paired = graph.undirected().induced(by: [1])
        #expect(paired.edgesLeaving().map { paired.base[$0] }.sorted() == [1, 2, 3, 5])
        #expect(paired.edgesEntering().map { paired.base[$0] }.sorted() == [1, 2, 3, 5])
        #expect(paired.degree(of: 1) == 2)
        #expect(paired.edgeCount == 1)
    }

    @Test func preservesPartitionsPropertiesAndOriginalCosts() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0[Name.self] = "A" }
        let b = graph.addVertex()
        let excluded = graph.addVertex()
        let c = graph.addVertex()
        let inserted = graph.addEdge(from: a, to: b) { $0[Capacity.self] = 4 }
        let edge = try #require(inserted)
        let bipartite = try #require(graph.bipartiteView())
        let sub = bipartite.induced(by: [c, a, b])
        #expect(Array(sub.leftPartition()) == [c, a])
        #expect(Array(sub.rightPartition()) == [b])
        #expect(sub.partition(of: excluded) == nil)
        #expect(sub[a][Name.self] == "A")
        #expect(sub[edge][Capacity.self] == 4)
        #expect(sub.edge(from: a, to: b) == edge)
        let restricted = graph.induced(by: [a, b])
        let cost = restricted.costFromBase(CostDefinition<AdjacencyList, Int> { _, graph in graph.vertexCount })
        #expect(cost.costToExplore(edge, restricted) == 4)
    }

    @Test func finiteSelectionOfAnImplicitTreeIsStillAcyclic() {
        func tips<G: DirectedAcyclicGraph & VertexListGraph>(_ graph: G) -> [G.VertexDescriptor] {
            graph.vertices().filter { graph.isSink(vertex: $0) }
        }
        // Each non-root vertex identifies its incoming edge.
        struct BinaryTree: RootedTree {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let root = 1
            func outgoingEdges(of vertex: Int) -> [Int] { [2 * vertex, 2 * vertex + 1] }
            func outDegree(of vertex: Int) -> Int { 2 }
            func source(of edge: Int) -> Int? { edge / 2 }
            func destination(of edge: Int) -> Int? { edge }
        }
        let forest = BinaryTree().induced(by: [6, 2, 3, 4, 5])
        #expect(tips(forest) == [6, 4, 5])
        #expect(forest.edgeCount == 3)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func topologicalOrderIsIndependentOfSelectionOrder() throws {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 1)
                (1, 2, 2)
                (2, 3, 3)
            }
            let dag = try #require(graph.acyclicView())
            let sub = dag.induced(by: [3, 1, 0])
            #expect(sub.vertices() == [3, 1, 0])
            #expect(Array(sub.topologicalOrder) == [0, 1, 3])
            #expect(Array(sub.reversed().topologicalOrder) == [3, 1, 0])
            let integers = LazyIncidenceGraph { (n: Int) in [n + 1, n + 2] }
            #expect(integers.induced(by: 0 ... 5).pathCount(from: 0, to: 5) == 8)
        }
    #endif
}
