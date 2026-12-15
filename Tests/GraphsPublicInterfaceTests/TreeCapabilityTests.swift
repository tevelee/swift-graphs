import Graphs
import Testing

struct TreeCapabilityTests {
    /// A forward-only tree whose edges are identified by their destination.
    private struct Star: Tree {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let root = 0
        let vertexCount = 4
        var topologicalOrder: Range<Int> { 0 ..< vertexCount }
        func vertices() -> Range<Int> { topologicalOrder }
        func source(of edge: Int) -> Int? { root }
        func destination(of edge: Int) -> Int? { edge }
        func outgoingEdges(of vertex: Int) -> Range<Int> { vertex == root ? 1 ..< vertexCount : 0 ..< 0 }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
    }

    @Test func aForwardOnlyTreeSupportsDownwardTraversalAndFiltering() {
        let star = Star()
        #expect(Array(star.successors(of: star.root)) == [1, 2, 3])
        #expect(Array(star.topologicalOrder.reversed()) == [3, 2, 1, 0])
        let leaves = star.filterVertices { $0 != star.root }
        #expect(Array(leaves.topologicalOrder) == [1, 2, 3])
        #expect(leaves.outDegree(of: 1) == 0)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    extension TreeCapabilityTests {
        @Test func graphFamiliesSupplyOrdersWithoutSorting() {
            let star = StarGraph(n: 3)
            #expect(star.root == star.center)
            #expect(Array(star.reversed().topologicalOrder) == [0, 1, 2, 3])
            #expect(star.parent(of: 1) == 3)
            #expect(star.parent(of: 3) == nil)
            #expect(Array(star.topologicalOrder) == [3, 2, 1, 0])
            #expect(Array(StarGraph(n: 0).topologicalOrder) == [0])
            #expect(PathGraph(n: 0).topologicalOrder.isEmpty)
            #expect(Array(PathGraph(n: 4).reversed().topologicalOrder) == [3, 2, 1, 0])
        }
    }
#endif
