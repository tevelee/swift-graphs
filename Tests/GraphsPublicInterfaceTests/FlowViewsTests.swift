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

@Test func customFlowFindsSaturatedReverseIncidencesThroughAnEdgeList() {
    // The edge list stores two equal roads against the flow. A loop needs only one orientation.
    struct Roads: UndirectedIncidenceGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var exposesBothIncidences = true
        func edges() -> [Int] { [1, 1, 2] }
        func outgoingEdges(of vertex: Int) -> [Int] {
            if vertex == 0 { return exposesBothIncidences ? [0, 0] : [] }
            return exposesBothIncidences ? [1, 1, 2, 2] : [1, 1, 2]
        }
        func source(of edge: Int) -> Int? { edge == 0 ? 0 : 1 }
        func destination(of edge: Int) -> Int? { edge == 1 ? 0 : 1 }
        func edgeIdentity(of edge: Int) -> Int { edge == 2 ? 1 : 0 }
    }

    let flow = MaximumFlowResult(
        flowValue: 2,
        edgeFlows: [0: 2, 1: 0, 2: 0],
        residualCapacities: [0: 0, 1: 2, 2: 0],
        cutEdges: [0, 0],
        sourceSideVertices: Set([0]),
        sinkSideVertices: Set([1])
    )
    func saturated(_ graph: some EdgeListGraph<Int, Int>) -> [Int] {
        flow.saturatedEdges(in: graph)
    }
    #expect(saturated(Roads()) == [2, 0, 0])
    #expect(saturated(Roads(exposesBothIncidences: false)) == [2])
}

@Test func restoringAFlowKeepsTheCutsUndirectedMembership() throws {
    let roads = InlineGraph(edges: [(1, 0), (1, 0)]).indexingIncomingEdges().undirected()
    let crossing = Array(roads.outgoingEdges(of: 0))
    let forward = try #require(crossing.first)
    let backward = try #require(Array(roads.outgoingEdges(of: 1)).first)
    let cut = MinimumCutResult(in: roads, cutWeight: UInt(6), partitionA: [0], partitionB: [1], cutEdges: crossing)
    let flow = MaximumFlowResult(edgeFlows: [forward: 6, backward: 0], residualCapacities: [forward: 0, backward: 6], cut: cut)

    #expect(flow.flowValue == 6)
    #expect(flow.sourceSideVertices == [0] && flow.sinkSideVertices == [1])
    #expect(flow.cutEdges == [forward, forward])
    #expect(flow.isCutEdge(forward) && flow.isCutEdge(backward))
    #expect(flow.minimumCut == cut)
    #expect(flow[backward] == 0 && flow.residualCapacity(of: backward) == 6)
    try flow.verify(in: roads, from: 0, to: 1, capacity: .uniform(3))
}

@Test func flowInitializerReferencesKeepTheOriginalFieldOrder() {
    typealias Flow = MaximumFlowResult<Int, Int, UInt>
    let assemble = Flow.init
    let flow = assemble(4, [7: 4], [7: 0], [7], [0], [1])
    #expect(flow.flowValue == 4 && flow.cutEdges == [7])
    #expect(flow.sourceSideVertices == [0] && flow.sinkSideVertices == [1])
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
    let restored = MaximumFlowResult(edgeFlows: flow.edgeFlows, residualCapacities: flow.residualCapacities, cut: cut)
    let again = restored.minimumCut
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
        let flow = links.flow(from: 0, to: 2).maximum(capacity: .value)
        let cut = flow.minimumCut
        #expect(cut.cutWeight == .seconds(2))
        #expect(cut.partitionA == [0, 1])
        #expect(cut.partitionB == [2])
        #expect(cut.cutEdges == Array(links.outgoingEdges(of: 1)))
    }
#endif

@Test func savedFlowUsesBothMapsAndKeepsIsolatesWithoutReadingRows() {
    let a = SimpleEdge(source: 0, destination: 1)
    let b = SimpleEdge(source: 1, destination: 2)
    let loop = SimpleEdge(source: 1, destination: 1)
    let flow = MaximumFlowResult(
        flowValue: 3,
        edgeFlows: [a: 3, b: 3],
        residualCapacities: [a: 1, loop: 2],
        cutEdges: [b],
        sourceSideVertices: [0, 1],
        sinkSideVertices: [2, 3]
    )
    let pipes = LazyIncidenceGraph(neighbors: { (_: Int) -> [Int] in
        Issue.record("Rebuilding a residual graph should only resolve endpoints")
        return []
    })
    func restore(_ graph: some IncidenceGraph<Int, SimpleEdge<Int>>) -> KeyedGraph<Int, NoValue, MaximumFlowResult<Int, SimpleEdge<Int>, Int>.ResidualArc> {
        flow.residualGraph(in: graph)
    }
    let network = restore(pipes)
    #expect(Set(network.vertices()) == [0, 1, 2, 3])
    #expect(network.edgeCount == 4)
    #expect(network.edges(from: 0, to: 1).map { network[$0].capacity } == [1])
    #expect(network.edges(from: 1, to: 0).map { network[$0].capacity } == [3])
    #expect(network.edges(from: 2, to: 1).map { network[$0].original } == [b])
    #expect(network.edges(from: 1, to: 1).map { network[$0].capacity } == [2])
    let order = [3, 0, 2, 1]
    #expect(Array(restore(pipes.withVertices(order)).vertices()) == order)
}

@Test func savedFlowUsesEdgeOrderEvenWithoutAVertexList() {
    struct Pipes: IncidenceGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        func edges() -> [Int] { [2, 0, 1] }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? edges() : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }
    let flow = MaximumFlowResult(
        flowValue: 6,
        edgeFlows: [0: 1, 1: 2, 2: 3],
        residualCapacities: [0: 0, 1: 0, 2: 0],
        cutEdges: [2, 0, 1],
        sourceSideVertices: [0],
        sinkSideVertices: [1]
    )
    let network = flow.residualGraph(in: Pipes())
    #expect(network.edges(from: 1, to: 0).map { network[$0].original } == [2, 0, 1])
}
