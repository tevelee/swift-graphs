import Graphs
import Testing

struct StructureVerificationTests {
    @Test func sidesIncludeIsolatesAndIgnoreDirection() throws {
        var graph = KeyedGraph<Int, NoValue, NoValue>()
        for v in 0 ... 3 { graph.addVertex(v) }
        graph.addEdge(from: 1, to: 0, value: NoValue())
        graph.addEdge(from: 2, to: 1, value: NoValue())
        try graph.verifyBipartition(left: [0, 2], right: [1, 3])
        #expect(throws: VerificationError.invalidPartition) { try graph.verifyBipartition(left: [0, 2], right: [1]) }
        #expect(throws: VerificationError.invalidPartition) { try graph.verifyBipartition(left: [0, 2, 2], right: [1, 3]) }
        #expect(throws: VerificationError.invalidPartition) { try graph.verifyBipartition(left: [0, 1], right: [2, 3]) }
    }

    @Test func directedAndWeakCyclesHaveDifferentMeanings() throws {
        let dag = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)])
        try dag.verifyOddCycle([0, 1, 2])
        let cycle = TopologicalSortResult(sortedVertices: [Int](), hasCycle: true, cycleVertices: [0, 1, 2])
        #expect(throws: VerificationError.invalidCycle) { try cycle.verify(in: dag) }
        #expect(throws: VerificationError.invalidCycle) { try dag.verifyOddCycle([0, 1]) }
        #expect(throws: VerificationError.invalidCycle) { try dag.verifyOddCycle([0, 1, 0]) }
        #expect(throws: VerificationError.invalidCycle) { try dag.verifyOddCycle([0, 1, 3]) }
        try cycle.verify(in: InlineGraph(edges: [(0, 1), (1, 2), (2, 0)]))
        // Every link exists, but only against the direction of the listed cycle.
        #expect(throws: VerificationError.invalidCycle) { try cycle.verify(in: InlineGraph(edges: [(1, 0), (2, 1), (0, 2)])) }
        // The last vertex does not lead back to the first.
        #expect(throws: VerificationError.invalidCycle) { try InlineGraph(edges: [(0, 1), (1, 2)]).verifyOddCycle([0, 1, 2]) }
        let loop = InlineGraph(edges: [(0, 0)])
        try loop.verifyOddCycle([0])
        try TopologicalSortResult(sortedVertices: [Int](), hasCycle: true, cycleVertices: [0]).verify(in: loop)
    }

    @Test func orderMustBeCompleteAndRespectEdges() throws {
        let graph = InlineGraph(edges: [(1, 2), (0, 2)])
        try TopologicalSortResult(sortedVertices: [1, 0, 2]).verify(in: graph)
        for order in [[0, 1], [1, 0, 0], [1, 2, 0], [1, 2, 7]] {
            #expect(throws: VerificationError.invalidOrder) { try TopologicalSortResult(sortedVertices: order).verify(in: graph) }
        }
        let missing = TopologicalSortResult(sortedVertices: [0], hasCycle: true)
        #expect(throws: VerificationError.invalidCycle) { try missing.verify(in: graph) }
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            let cyclic = InlineGraph(edges: [(0, 1), (1, 0), (1, 2)])
            try cyclic.topologicalSort(using: .kahn()).verify(in: cyclic)
            try cyclic.topologicalSort(using: .dfs()).verify(in: cyclic)
        #endif
    }
}
