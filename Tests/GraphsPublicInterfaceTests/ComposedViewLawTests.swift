import Graphs
import Testing

struct ComposedViewLawTests {
    private enum Origin: EdgeProperty { static let defaultValue = -1 }
    private typealias Edge = KeyedEdge<Int>
    private let vertices = [0, 1, 2, 3]
    private let pairs = [(0, 1), (0, 1), (1, 0), (2, 1), (2, 2)]

    // Keep insertion identities separate from the endpoint table. No view supplies
    // the expected orientation, multiplicity, degree or membership of a row.
    @Test func allVertexAndEdgeSelections() throws {
        var graph = KeyedGraph<Int, Int, Int>()
        for vertex in vertices { graph[vertex] = vertex }
        let edges = try pairs.enumerated().map { index, pair in
            let inserted = graph.addEdge(from: pair.0, to: pair.1, value: index)
            return try #require(inserted)
        }
        let split = { (vertex: Int) -> BipartitePartition in vertex.isMultiple(of: 2) ? .left : .right }
        #expect(graph.bipartiteView(partition: split) == nil)
        let loop = try #require(edges.last)
        let bipartite = try #require(graph.filterEdges { $0 != loop }.bipartiteView(partition: split))

        for vertexMask in 0 ..< (1 << vertices.count) {
            let visible = vertices.filter { vertexMask & (1 << $0) != 0 }
            for edgeMask in 0 ..< (1 << edges.count) {
                let selected = edges.indices.filter { edgeMask & (1 << $0) != 0 }
                let keep = Set(selected.map { edges[$0] })
                let expected = selected.filter { visible.contains(pairs[$0].0) && visible.contains(pairs[$0].1) }
                let before = graph.withEdgeProperty(for: Origin.self) { edge, base in base.source(of: edge) ?? -1 }
                    .filterVertices(where: visible.contains).filterEdges(where: keep.contains).reversed().memoized()
                let after = graph.memoized().reversed().filterEdges(where: keep.contains).filterVertices(where: visible.contains)
                    .withEdgeProperty(for: Origin.self) { edge, base in base.source(of: edge) ?? -1 }
                guard matches(before, visible, edges, expected, computedBeforeReversal: true),
                    matches(after, visible, edges, expected, computedBeforeReversal: false)
                else {
                    Issue.record("Wrong reversed view for vertex mask \(vertexMask), edge mask \(edgeMask)")
                    return
                }

                // Reversal swaps the original endpoints. Flipping the incidence swaps them back.
                let indexed = graph.retainingEdges(keep).indexingIncomingEdges()
                let reversed = indexed.reversed().memoized().orderingOutgoingEdges { _, _ in false }
                let mixed = reversed.undirected().filterVertices(where: visible.contains).filterEdges { _ in true }.induced(by: vertices)
                for index in edges.indices {
                    let (from, to) = pairs[index]
                    let retained = expected.contains(index)
                    for flipped in [false, true] {
                        let source = flipped ? from : to
                        let destination = flipped ? to : from
                        let edge = edges[index]
                        let outgoing = mixed.outgoingEdges(of: source).filter { $0.base == edge && $0.flipped == flipped }
                        let incoming = mixed.incomingEdges(of: destination).filter { $0.base == edge && $0.flipped == flipped }
                        guard mixed.source(of: .init(base: edge, flipped: flipped)) == (retained ? source : nil),
                            mixed.destination(of: .init(base: edge, flipped: flipped)) == (retained ? destination : nil),
                            outgoing.count == (retained ? 1 : 0), incoming.count == outgoing.count
                        else {
                            Issue.record("Wrong orientation for vertex mask \(vertexMask), edge mask \(edgeMask), edge \(index), flipped \(flipped)")
                            return
                        }
                    }
                }

                let partitioned = bipartite.filterEdges(where: keep.contains).reversed()
                    .withEdgeProperty(for: Origin.self) { edge, base in base.source(of: edge) ?? -1 }
                    .memoized().filterVertices(where: visible.contains)
                guard partitioned.leftPartition().sorted() == visible.filter({ split($0) == .left }),
                    partitioned.rightPartition().sorted() == visible.filter({ split($0) == .right }),
                    vertices.allSatisfy({ partitioned.partition(of: $0) == (visible.contains($0) ? split($0) : nil) }),
                    matches(partitioned, visible, edges, expected.filter { edges[$0] != loop }, computedBeforeReversal: false)
                else {
                    Issue.record("Wrong bipartite view for vertex mask \(vertexMask), edge mask \(edgeMask)")
                    return
                }
            }
        }
    }

    private func matches<G: VertexListGraph & EdgeListGraph & BidirectionalGraph & EdgePropertyGraph>(
        _ graph: G,
        _ visible: [Int],
        _ edges: [Edge],
        _ expected: [Int],
        computedBeforeReversal: Bool
    ) -> Bool where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
        func sameEdges(_ actual: some Sequence<Edge>, _ indices: [Int]) -> Bool {
            let row = Array(actual)
            return row.count == indices.count && Set(row) == Set(indices.map { edges[$0] })
        }
        guard graph.vertices().sorted() == visible, graph.vertexCount == visible.count,
            graph.edgeCount == expected.count, sameEdges(graph.edges(), expected)
        else { return false }
        for index in expected {
            let (from, to) = pairs[index]
            let edge = edges[index]
            guard graph.source(of: edge) == to, graph.destination(of: edge) == from,
                graph[edge][Origin.self] == (computedBeforeReversal ? from : to)
            else { return false }
        }
        for vertex in visible {
            let outgoing = expected.filter { pairs[$0].1 == vertex }
            let incoming = expected.filter { pairs[$0].0 == vertex }
            guard graph.outDegree(of: vertex) == outgoing.count, graph.inDegree(of: vertex) == incoming.count,
                sameEdges(graph.outgoingEdges(of: vertex), outgoing), sameEdges(graph.incomingEdges(of: vertex), incoming)
            else { return false }
        }
        return true
    }
}
