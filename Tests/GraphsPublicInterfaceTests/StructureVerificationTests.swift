import Graphs
import Testing

struct StructureVerificationTests {
    @Test func unindexedListsCheckOnlyLiveEdges() throws {
        try checkEdits(.ordered())
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            try checkEdits(.coo())
        #endif
    }

    private func checkEdits<Store: EdgeStorage<OrderedVertexStorage.Vertex>>(_ store: Store) throws {
        var graph = AdjacencyList.with(edges: store)
        let vertices = (0 ..< 4).map { _ in graph.addVertex() }
        let a = vertices[0]
        let b = vertices[1]
        let c = vertices[2]
        let isolated = vertices[3]
        let order = TopologicalSortResult(sortedVertices: vertices)
        let cycle = TopologicalSortResult(sortedVertices: [], hasCycle: true, cycleVertices: [a, b, c])
        graph.addEdge(from: a, to: b)
        let closing = graph.addEdge(from: c, to: a)
        graph.addEdge(from: b, to: c)
        graph.addEdge(from: a, to: b)
        try cycle.verify(in: graph)
        #expect(throws: VerificationError.invalidOrder) { try order.verify(in: graph) }

        graph.remove(edge: try #require(closing))
        try order.verify(in: graph)
        try graph.verify(bipartition: (left: [a, c], right: [b, isolated]))
        #expect(throws: VerificationError.invalidPartition) { try graph.verify(bipartition: (left: [a, c], right: [b])) }
        #expect(throws: VerificationError.invalidCycle) { try graph.verify(oddCycle: [a, b, c]) }

        graph.addEdge(from: a, to: c)
        try order.verify(in: graph)
        try graph.verify(oddCycle: [a, b, c])
        #expect(throws: VerificationError.invalidCycle) { try cycle.verify(in: graph) }
        #expect(throws: VerificationError.invalidPartition) { try graph.verify(bipartition: (left: [a, c], right: [b, isolated])) }
    }

    @Test func sidesIncludeIsolatesAndIgnoreDirection() throws {
        var graph = KeyedGraph<Int, NoValue, NoValue>()
        for v in 0 ... 3 { graph.addVertex(v) }
        graph.addEdge(from: 1, to: 0, value: NoValue())
        graph.addEdge(from: 2, to: 1, value: NoValue())
        try graph.verify(bipartition: (left: [0, 2], right: [1, 3]))
        #expect(throws: VerificationError.invalidPartition) { try graph.verify(bipartition: (left: [0, 2], right: [1])) }
        #expect(throws: VerificationError.invalidPartition) { try graph.verify(bipartition: (left: [0, 2, 2], right: [1, 3])) }
        #expect(throws: VerificationError.invalidPartition) { try graph.verify(bipartition: (left: [0, 1], right: [2, 3])) }
    }

    @Test func directedAndWeakCyclesHaveDifferentMeanings() throws {
        let dag = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)])
        try dag.verify(oddCycle: [0, 1, 2])
        let cycle = TopologicalSortResult(sortedVertices: [Int](), hasCycle: true, cycleVertices: [0, 1, 2])
        #expect(throws: VerificationError.invalidCycle) { try cycle.verify(in: dag) }
        #expect(throws: VerificationError.invalidCycle) { try dag.verify(oddCycle: [0, 1]) }
        #expect(throws: VerificationError.invalidCycle) { try dag.verify(oddCycle: [0, 1, 0]) }
        #expect(throws: VerificationError.invalidCycle) { try dag.verify(oddCycle: [0, 1, 3]) }
        try cycle.verify(in: InlineGraph(edges: [(0, 1), (1, 2), (2, 0)]))
        // Every link exists, but only against the direction of the listed cycle.
        #expect(throws: VerificationError.invalidCycle) { try cycle.verify(in: InlineGraph(edges: [(1, 0), (2, 1), (0, 2)])) }
        // The last vertex does not lead back to the first.
        #expect(throws: VerificationError.invalidCycle) { try InlineGraph(edges: [(0, 1), (1, 2)]).verify(oddCycle: [0, 1, 2]) }
        let loop = InlineGraph(edges: [(0, 0)])
        try loop.verify(oddCycle: [0])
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
