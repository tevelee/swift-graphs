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

@Test func savedCutSharesItsMembershipIndexWithTheFlow() {
    final class Edge: Hashable {
        var hashes = 0
        var comparisons = 0

        static func == (lhs: Edge, rhs: Edge) -> Bool {
            lhs.comparisons += 1
            return lhs === rhs
        }

        func hash(into hasher: inout Hasher) {
            hashes += 1
            hasher.combine(ObjectIdentifier(self))
        }
    }

    let edges = (0 ..< 128).map { _ in Edge() }
    let crossing = edges + [edges[0]]
    let flow = MaximumFlowResult<Int, Edge, Int>(
        flowValue: crossing.count,
        edgeFlows: [:],
        residualCapacities: [:],
        cutEdges: crossing,
        sourceSideVertices: [0],
        sinkSideVertices: [1]
    )
    for edge in edges { edge.hashes = 0 }
    let cut = flow.minimumCut
    let again = flow.minimumCut
    #expect(edges.allSatisfy { $0.hashes == 0 })
    #expect(cut.cutEdges == crossing)
    #expect(again == cut)

    // Compare identical lookups so hash collisions do not affect the bound.
    let outside = Edge()
    func comparisons(_ contains: (Edge) -> Bool) -> Int {
        let queries = edges + [outside]
        for edge in queries { edge.comparisons = 0 }
        #expect(edges.allSatisfy { contains($0) })
        #expect(!contains(outside))
        return queries.reduce(0) { $0 + $1.comparisons }
    }
    #expect(comparisons(flow.isCutEdge) == comparisons(cut.isCutEdge))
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
