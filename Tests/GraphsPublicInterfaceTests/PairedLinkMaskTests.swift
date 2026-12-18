import Graphs
import Testing

struct PairedLinkMaskTests {
    private final class Links: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        // The first link occurs twice. Keep a reciprocal link, a loop and a third endpoint.
        let ends = [(0, 1), (1, 0), (1, 1), (2, 0)]
        var reads = 0

        func vertices() -> Range<Int> { 0 ..< 3 }
        func edges() -> [Int] { [0, 0, 1, 2, 3] }
        func source(of edge: Int) -> Int? { ends[edge].0 }
        func destination(of edge: Int) -> Int? { ends[edge].1 }

        func outgoingEdges(of v: Int) -> [Int] {
            reads += 1
            return edges().filter { ends[$0].0 == v }
        }

        func incomingEdges(of v: Int) -> [Int] {
            reads += 1
            return edges().filter { ends[$0].1 == v }
        }
    }

    private typealias Edge = UndirectedGraphView<Links>.EdgeDescriptor
    private func id(_ edge: Edge) -> Int { 2 * edge.base + (edge.flipped ? 1 : 0) }

    private func check<G: UndirectedIncidenceGraph & VertexListGraph & EdgeListGraph>(
        _ graph: G,
        input: Links,
        reversed: Bool = false
    ) throws where G.EdgeDescriptor == Edge, G.VertexDescriptor == Int {
        let incidences = input.edges().flatMap { [2 * $0, 2 * $0 + 1] }
        for mask in 0 ..< 256 {
            let context: Comment = "\(G.self), mask \(mask)"
            func keep(_ i: Int) -> Bool { mask & (1 << i) != 0 }
            let visible = incidences.filter(keep)
            let paired = visible.allSatisfy { keep($0 ^ 1) }
            let filtered = graph.filterEdges { keep(id($0)) }
            let count = paired ? visible.count / 2 : visible.count
            try #require(filtered.exposesBothIncidences == paired, context)
            try #require(filtered.edgeCount == count, context)
            try #require(Array(filtered.edges()).count == count, context)
            for vertex in input.vertices() {
                let expected = visible.filter { i in
                    let (a, b) = input.ends[i / 2]
                    return ((i % 2 == 1) != reversed ? b : a) == vertex
                }
                let actual = filtered.outgoingEdges(of: vertex).map(id).sorted()
                try #require(actual == expected.sorted(), context)
            }

            // Filtering can split a pair. Selecting either incidence keeps the entire link.
            let before = input.reads
            let selected = graph.retainingEdges(visible.map { Edge(base: $0 / 2, flipped: !$0.isMultiple(of: 2)) })
            try #require(input.reads == before, context)
            let expected = incidences.filter { keep($0) || keep($0 ^ 1) }.sorted()
            let actual = input.vertices().flatMap { selected.outgoingEdges(of: $0).map(id) }.sorted()
            try #require(actual == expected, context)
        }
    }

    @Test func everyOrientationMaskPreservesMultiplicityThroughViews() throws {
        let input = Links()
        let links = input.undirected()
        try check(links, input: input)
        try check(links.reversed(), input: input, reversed: true)
        try check(links.memoized(), input: input)
        try check(links.orderingOutgoingEdges { $0.base < $1.base }, input: input)
        try check(links.indexingIncomingEdges(), input: input)
        try check(links.induced(by: [1, 0, 2]), input: input)
        try check(links.retainingEdges(links.edges()), input: input)
        try check(links.memoized().reversed().orderingOutgoingEdges { $0.base < $1.base }, input: input, reversed: true)
    }
}
