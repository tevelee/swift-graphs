import Graphs
import Testing

struct TreeCapabilityTests {
    /// An implicit star. Its edge descriptors are the leaves.
    private struct Star: Tree {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let root = 0
        let vertexCount = 4
        var topologicalOrder: Range<Int> { 0 ..< vertexCount }
        func vertices() -> Range<Int> { topologicalOrder }
        func source(of edge: Int) -> Int? { root }
        func destination(of edge: Int) -> Int? { edge }
        func incomingEdges(of vertex: Int) -> [Int] { vertex == root ? [] : [vertex] }
        func outgoingEdges(of vertex: Int) -> Range<Int> { vertex == root ? 1 ..< vertexCount : 0 ..< 0 }
        func inDegree(of vertex: Int) -> Int { vertex == root ? 0 : 1 }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
    }

    @Test func aTreeSuppliesParentEdgesAndAnOrder() {
        let star = Star()
        #expect(star.parent(of: star.root) == nil)
        #expect(star.parent(of: 3) == star.root)
        let leaves = star.filterVertices { $0 != star.root }
        #expect(Array(leaves.topologicalOrder) == [1, 2, 3])
        #expect(leaves.inDegree(of: 1) == 0)
        #expect(Array(star.reversed().topologicalOrder) == [3, 2, 1, 0])
    }
}
