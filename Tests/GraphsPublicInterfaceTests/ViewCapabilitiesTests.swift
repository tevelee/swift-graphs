import Graphs
import Testing

struct ViewCapabilitiesTests {
    private enum Fee: EdgeProperty { static let defaultValue = 0 }

    @Test func lookupFollowsReversalAndSkipsFilteredParallelEdges() throws {
        var graph = KeyedGraph<String, Int, Int>()
        graph["a"] = 0
        graph["b"] = 1
        let first = graph.addEdge(from: "a", to: "b", value: 3)
        let second = graph.addEdge(from: "a", to: "b", value: 4)
        let original = try #require(first)
        let survivor = try #require(second)
        let reversed = graph.reversed()
        #expect(reversed.edge(from: "b", to: "a") == original)
        #expect(reversed.edge(from: "a", to: "b") == nil)
        let filtered = reversed.filterEdges { $0 != original }
        #expect(filtered.edge(from: "b", to: "a") == survivor)
        #expect(filtered.filterVertices { $0 != "b" }.edge(from: "b", to: "a") == nil)
        #expect(filtered.filterVertices { $0 != "a" }.edge(from: "b", to: "a") == nil)
    }

    @Test func composedViewsKeepTheSuppliedPartitionsAndVisibleMembership() throws {
        var graph = AdjacencyList()
        let left = graph.addVertex()
        let right = graph.addVertex()
        let hidden = graph.addVertex()
        let isolate = graph.addVertex()
        graph.addEdge(from: left, to: right)
        graph.addEdge(from: left, to: hidden)
        let known = try #require(graph.bipartiteView())
        let view = known.reversed().memoized().filterVertices { $0 != hidden }
        #expect(Array(view.leftPartition()) == [left, isolate])
        #expect(Array(view.rightPartition()) == [right])
        #expect(view.partition(of: hidden) == nil)
        #expect(view.partition(of: isolate) == .left)
        #expect(view.partition(of: right) == .right)
        #expect(view.filterEdges { _ in false }.partition(of: right) == .right)
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            let matching = view.maximumMatching()
            #expect(matching.partner(of: left) == right)
            #expect(matching.unmatchedVertices == [isolate])
        #endif
    }

    @Test func aMemoizedCostReadsTheReceivingGraph() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let inserted = graph.addEdge(from: a, to: b) { $0[Fee.self] = 3 }
        let edge = try #require(inserted)
        let original = graph.memoized()
        let cost = original.costFromBase(CostDefinition<AdjacencyList, Int> { edge, graph in graph[edge][Fee.self] })
        graph[edge][Fee.self] = 7
        #expect(cost.costToExplore(edge, original) == 3)
        #expect(cost.costToExplore(edge, graph.memoized()) == 7)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func filteredGridsKeepTheOriginalCellCoordinates() {
            let origin = GridGraph.Vertex(x: 0, y: 0)
            let neighbor = GridGraph.Vertex(x: 1, y: 0)
            let grid = GridGraph(width: 2, height: 2).filterVertices { $0.y == 0 }
            var cells = grid.vertexMap(repeating: 3)
            cells[neighbor] = 5
            #expect(cells[origin] == 3)
            #expect(cells[neighbor] == 5)
            #expect(grid.edge(from: origin, to: neighbor) != nil)
            #expect(grid.edge(from: origin, to: .init(x: 0, y: 1)) == nil)
        }
    #endif
}

@Test func orderingPreservesPartitionsEvenWhenFilteringIsolatesARightVertex() throws {
    let graph = InlineGraph(edges: [("A", "B"), ("B", "C"), ("C", "D")])
    let known = try #require(graph.bipartiteView())
    let ordered = known.filterEdges { $0.source == "B" }.orderingOutgoingEdges { $0.destination < $1.destination }

    #expect(Array(ordered.leftPartition()) == ["A", "C"])
    #expect(Array(ordered.rightPartition()) == ["B", "D"])
    #expect(ordered.partition(of: "D") == .right)
    #expect(ordered.partition(of: "unknown") == nil)
    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        let matching = ordered.maximumMatching()
        #expect(matching.unmatchedRightVertices == ["D"])
        #expect(matching.partner(of: "C") == "B")
        #expect(matching.matchingEdges == graph.outgoingEdges(of: "B"))
    #endif
}

@Test func mirroringSwapsChildrenAndKeepsTheDeclaredPartitions() throws {
    let tree = LazyBinaryTree(root: 1) { n in (n * 2, n * 2 + 1) }.indexed(throughDepth: 1)
    let known = try #require(tree.bipartiteView { $0 == 1 ? .right : .left })
    let mirrored = known.mirrored()

    #expect(Array(mirrored.children(of: 1)) == [3, 2])
    #expect(Array(mirrored.leftPartition()) == [2, 3])
    #expect(Array(mirrored.rightPartition()) == [1])
    #expect(mirrored.partition(of: 2) == .left)
    #expect(mirrored.partition(of: 1) == .right)
    #expect(mirrored.partition(of: 4) == nil)
    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        let matching = mirrored.maximumMatching()
        #expect(matching.unmatchedRightVertices.isEmpty)
        #expect(matching.unmatchedLeftVertices.count == 1)
        #expect(matching.matchingSize == mirrored.maximumMatching(using: .blossom()).matchingSize)
    #endif
}
