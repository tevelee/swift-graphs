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
    #expect(flow.minimumCut.cutWeight == 3 && flow.minimumCut.cutEdges == [c])
}
