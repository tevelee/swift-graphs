import Graphs
import Testing

struct ComposedViewLawTests {
    private enum Origin: EdgeProperty { static let defaultValue = -1 }
    private typealias Edge = KeyedEdge<Int>
    private let vertices = [0, 1, 2, 3]
    private let pairs = [(0, 1), (0, 1), (1, 0), (2, 1), (2, 2)]

    // Keep insertion identities separate from the endpoint table. No view supplies
    // the expected orientation, multiplicity, degree or membership of a row.
    private func fixture() throws -> (KeyedGraph<Int, Int, Int>, [Edge]) {
        var graph = KeyedGraph<Int, Int, Int>()
        for vertex in vertices { graph[vertex] = vertex }
        let edges = try pairs.enumerated().map { index, pair in
            let inserted = graph.addEdge(from: pair.0, to: pair.1, value: index)
            return try #require(inserted)
        }
        return (graph, edges)
    }

    @Test func allVertexAndEdgeSelections() throws {
        let (graph, edges) = try fixture()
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

    @Test(arguments: [0, 1, 2, 4])
    func partiallyReadSelectionSurvivesCacheChanges(capacity: Int) throws {
        let (graph, edges) = try fixture()
        for vertexMask in 0 ..< (1 << vertices.count) {
            let listing = [2, 0, 1, 3].filter { vertexMask & (1 << $0) != 0 }
            for edgeMask in 0 ..< (1 << edges.count) {
                let allowed = edges.indices.filter { edgeMask & (1 << $0) != 0 }
                let visible = allowed.filter { listing.contains(pairs[$0].0) && listing.contains(pairs[$0].1) }
                let expected = listing.flatMap { v in visible.filter { pairs[$0].0 == v } }
                let inner = graph.filterEdges { allowed.contains(graph[$0]) }.memoized(capacity: 1)
                let view = inner.induced(by: listing).orderingOutgoingEdges { graph[$0] > graph[$1] }
                    .reversed().memoized(capacity: capacity)

                let context = "Vertex mask \(vertexMask), edge mask \(edgeMask), capacity \(capacity)"
                var cursor = view.edges().makeIterator()
                guard cursor.next() == expected.first.map({ edges[$0] }) else {
                    Issue.record("\(context), wrong listing prefix")
                    return
                }

                // Reversal keeps lookup in the sorted original row. Listing still uses insertion order.
                for v in vertices + [0] {
                    if v == 3 {
                        inner.invalidate()
                        view.invalidate()
                    }
                    let incoming = visible.filter { pairs[$0].0 == v }.reversed()
                    let outgoing = visible.filter { pairs[$0].1 == v }
                    for u in vertices {
                        let first = incoming.first { pairs[$0].1 == u }
                        guard view.edge(from: u, to: v) == first.map({ edges[$0] }) else {
                            Issue.record("\(context), wrong lookup from \(u) to \(v)")
                            return
                        }
                    }
                    guard view.incomingEdges(of: v) == incoming.map({ edges[$0] }),
                        view.outgoingEdges(of: v) == outgoing.map({ edges[$0] }),
                        view.inDegree(of: v) == incoming.count, view.outDegree(of: v) == outgoing.count
                    else {
                        Issue.record("\(context), wrong row at \(v)")
                        return
                    }
                }
                guard Array(IteratorSequence(cursor)) == expected.dropFirst().map({ edges[$0] }),
                    Array(view.edges()) == expected.map({ edges[$0] })
                else {
                    Issue.record("\(context), wrong resumed or restarted listing")
                    return
                }
                for id in edges.indices {
                    let included = visible.contains(id)
                    guard view.source(of: edges[id]) == (included ? pairs[id].1 : nil),
                        view.destination(of: edges[id]) == (included ? pairs[id].0 : nil)
                    else {
                        Issue.record("\(context), wrong endpoints for edge \(id)")
                        return
                    }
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
