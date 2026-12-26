import Graphs
import Testing

@Test func residualNetworkPreservesDirectionAndIdentity() {
    let base = InlineGraph(edges: [(0, 1), (0, 1), (1, 0), (1, 2)])
    let a = SimpleEdge(source: 0, destination: 1)
    let b = SimpleEdge(source: 1, destination: 0)
    let c = SimpleEdge(source: 1, destination: 2)
    let flow = MaximumFlowResult(
        flowValue: 3,
        edgeFlows: [a: 3, b: 0, c: 3],
        residualCapacities: [a: 1, b: 2, c: 0],
        cutEdges: [c],
        sourceSideVertices: Set([0, 1]),
        sinkSideVertices: Set([2])
    )
    let residual = flow.residualGraph(in: base)
    #expect(residual.edges(from: 1, to: 0).map { residual[$0].capacity } == [3, 2])
    #expect(residual.edgeCount == 4 && residual.vertexCount == 3)
    #expect(residual.edges(from: 1, to: 0).map { residual[$0].original } == [a, b])
    #expect(residual.edges(from: 1, to: 0).map { residual[$0].isReverse } == [true, false])
    #expect(flow.saturatedEdges(in: base) == [c])
    func savedCut<Capacity>(_ result: MaximumFlowResult<Int, SimpleEdge<Int>, Capacity>) -> MinimumCutResult<Int, SimpleEdge<Int>, Capacity> {
        result.minimumCut
    }
    let cut = savedCut(flow)
    #expect(cut.cutWeight == 3 && cut.cutEdges == [c])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @Test func savedCutAcceptsTheSameCapacityAsTheSolver() {
        let links = WeightedGraph<Int, Duration> {
            (0, 1, .seconds(3))
            (1, 2, .seconds(2))
        }
        let flow = links.maximumFlow(from: 0, to: 2, capacity: .value)
        let cut = flow.minimumCut
        #expect(cut.cutWeight == .seconds(2))
        #expect(cut.partitionA == [0, 1])
        #expect(cut.partitionB == [2])
        #expect(cut.cutEdges == Array(links.outgoingEdges(of: 1)))
    }
#endif
