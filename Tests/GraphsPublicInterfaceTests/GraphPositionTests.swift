import Graphs
import Testing

@Test func filteringPreservesTheSideOfEachVisibleChild() {
    let tree = LazyBinaryTree(root: 1) { n in (n * 2, n * 2 + 1) }
    for mask in 0 ..< 8 {
        let visible = Set((1 ... 3).filter { mask & (1 << ($0 - 1)) != 0 })
        let view = tree.filterVertices { visible.contains($0) }
        let left = visible.isSuperset(of: [1, 2]) ? tree.leftEdge(of: 1) : nil
        let right = visible.isSuperset(of: [1, 3]) ? tree.rightEdge(of: 1) : nil
        #expect(view.leftEdge(of: 1) == left)
        #expect(view.rightEdge(of: 1) == right)
        #expect(Array(view.outgoingEdges(of: 1)) == [left, right].compactMap { $0 })
    }
}

@Test func vertexPositionsRoundTripOnlyInsideTheOrdering() {
    for vertices in [[], [3], [3, 1, 2]] {
        let ordering = VertexOrdering(orderedVertices: vertices)
        for (index, vertex) in vertices.enumerated() {
            #expect(ordering.vertex(at: index) == vertex)
            #expect(ordering.position(of: vertex) == index)
        }
        #expect(ordering.position(of: 0) == nil)
        #expect(ordering.vertex(at: -1) == nil)
        #expect(ordering.vertex(at: vertices.count) == nil)
    }
}

#if compiler(>=6.2) && (os(macOS) || os(Linux)) && (!GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH)
    @Test func columnPastTheEndCannotAliasTheNextRow() async {
        await #expect(processExitsWith: .failure) {
            let map = GridGraph(width: 2, height: 2).vertexMap(repeating: 0)
            _ = map[.init(x: 2, y: 0)]
        }
    }
#endif

@Test func retainingBothSidesOfOneEdgeRestoresSymmetry() {
    let graph = WeightedGraph<Int, Int> {
        (0, 1, 1)
        (1, 2, 2)
    }.undirected()
    let mixed = graph.filterEdges { !($0.flipped && graph[$0] == 2) }
    #expect(!mixed.exposesBothIncidences)
    let pair = [0, 1].flatMap { mixed.outgoingEdges(of: $0) }.filter { graph[$0] == 1 }
    #expect(pair.count == 2)
    let symmetric = mixed.retainingEdges(pair)
    #expect(symmetric.exposesBothIncidences)
    #expect(symmetric.outDegree(of: 0) == 1)
    #expect(symmetric.outDegree(of: 1) == 1)
    #expect(symmetric.outDegree(of: 2) == 0)
}
