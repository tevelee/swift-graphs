import Graphs
import Testing

extension SinglePassLookupProperties {
    // The first link occurs twice with the same descriptor. The others
    // provide a reciprocal link, a loop and a third endpoint.
    private final class Links: VertexListGraph, EdgeListGraph, BidirectionalGraph {
        static let ends = [(0, 1), (1, 0), (1, 1), (2, 0)]
        static let links = [0, 0, 1, 2, 3]
        var outgoing: Set<Int> = []
        var incoming: Set<Int> = []
        var reopened = false

        func vertices() -> Range<Int> { 0 ..< 3 }
        func edges() -> [Int] { Self.links }
        func source(of edge: Int) -> Int? { Self.ends[edge].0 }
        func destination(of edge: Int) -> Int? { Self.ends[edge].1 }

        func outgoingEdges(of vertex: Int) -> [Int] {
            guard outgoing.insert(vertex).inserted else {
                reopened = true
                return []
            }
            return Self.links.filter { Self.ends[$0].0 == vertex }
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            guard incoming.insert(vertex).inserted else {
                reopened = true
                return []
            }
            return Self.links.filter { Self.ends[$0].1 == vertex }
        }
    }

    private typealias Edge = UndirectedGraphView<Links>.EdgeDescriptor
    private typealias Incidence = (id: Int, source: Int, target: Int)
    private func id(_ edge: Edge) -> Int { 2 * edge.base + (edge.flipped ? 1 : 0) }

    @Test func pairedLookupsKeepBothSinglePassRows() {
        let incidences = Links.links.flatMap { edge -> [Incidence] in
            let (u, v) = Links.ends[edge]
            return [(2 * edge, u, v), (2 * edge + 1, v, u)]
        }
        for mask in 0 ..< 256 {
            for subset in 0 ..< 8 {
                let vertices = (0 ..< 3).filter { subset & (1 << $0) != 0 }
                let visible = incidences.filter {
                    mask & (1 << $0.id) != 0 && vertices.contains($0.source) && vertices.contains($0.target)
                }
                for source in 0 ..< 3 {
                    guard checkRow(source, vertices: vertices, mask: mask, visible: visible) else { return }
                }
            }
        }
    }

    private func checkRow(_ source: Int, vertices: [Int], mask: Int, visible: [Incidence]) -> Bool {
        // Outgoing incidences start with the original links. Incoming
        // incidences start with their opposites, even after an outgoing sort.
        let from = visible.filter { $0.source == source }
        let to = visible.filter { $0.target == source }
        let outgoing = from.filter { $0.id.isMultiple(of: 2) } + from.filter { !$0.id.isMultiple(of: 2) }
        let incoming = (to.filter { !$0.id.isMultiple(of: 2) } + to.filter { $0.id.isMultiple(of: 2) }).map(\.id)

        for sorted in [false, true] {
            let ordered = sorted ? outgoing.sorted { $0.id > $1.id } : outgoing
            let expected = ordered.map(\.id)
            for target in 0 ..< 3 {
                let match = ordered.first { $0.target == target }?.id
                for reversed in [false, true] {
                    let input = Links()
                    let selected = input.undirected().filterEdges { mask & (1 << id($0)) != 0 }.induced(by: vertices)

                    func agrees<G: BidirectionalGraph & EdgeLookupGraph>(_ view: G) -> Bool
                    where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
                        // A reversed lookup swaps the query endpoints but
                        // still breaks ties in the original outgoing order.
                        let graph = view.memoized(capacity: 1)
                        let (u, v) = reversed ? (target, source) : (source, target)
                        let first = graph.edge(from: u, to: v).map(id)
                        let into = (reversed ? graph.outgoingEdges(of: source) : graph.incomingEdges(of: source)).map(id)
                        let out = (reversed ? graph.incomingEdges(of: source) : graph.outgoingEdges(of: source)).map(id)
                        let again = graph.edge(from: u, to: v).map(id)
                        guard first == match, again == match, out == expected, into == incoming, !input.reopened else {
                            let context = "mask \(mask), vertices \(vertices), \(source) to \(target), sorted \(sorted), reversed \(reversed)"
                            Issue.record(
                                """
                                \(context), expected \(String(describing: match)), rows \(expected) / \(incoming)
                                got \(String(describing: first)) then \(String(describing: again)), rows \(out) / \(into), reopened \(input.reopened)
                                """
                            )
                            return false
                        }
                        return true
                    }

                    if sorted {
                        let view = selected.orderingOutgoingEdges { id($0) > id($1) }
                        if !(reversed ? agrees(view.reversed()) : agrees(view)) { return false }
                    } else if !(reversed ? agrees(selected.reversed()) : agrees(selected)) {
                        return false
                    }
                }
            }
        }
        return true
    }

    @Test func filteringSortedRowsKeepsBothOrientations() {
        // Original outgoing incidences, then the opposites of the incoming
        // links at each selected vertex. Edge 0 occurs twice.
        let rows = [[2, 4, 1, 1, 5], [0, 0, 3, 7], [6]]
        for checkPairsFirst in [false, true] {
            for mask in 0 ..< 256 {
                let input = Links()
                func keep(_ index: Int) -> Bool { mask & (1 << index) != 0 }
                let graph = input.undirected().induced(by: [1, 0, 2])
                    .orderingOutgoingEdges { id($0) > id($1) }
                    .filterEdges { keep(id($0)) }
                    .memoized()
                let visible = rows.flatMap { $0.filter(keep) }
                let paired = visible.allSatisfy { keep($0 ^ 1) }
                let listing = paired ? [2, 4, 1, 1, 7].filter(keep) : visible
                if checkPairsFirst { #expect(graph.exposesBothIncidences == paired) }
                let incoming = graph.incomingEdges(of: 1).map(id)
                let outgoing = graph.outgoingEdges(of: 1).map(id)
                guard incoming == rows[0].map({ $0 ^ 1 }).filter(keep),
                    outgoing == rows[0].filter(keep).sorted(by: >),
                    graph.edges().map(id) == listing, graph.edgeCount == listing.count,
                    graph.exposesBothIncidences == paired, !input.reopened
                else {
                    Issue.record("Mask \(mask), expected \(listing), incoming \(incoming), outgoing \(outgoing), reopened \(input.reopened)")
                    return
                }
                graph.invalidate()
                #expect(graph.outgoingEdges(of: 1).isEmpty)
                #expect(input.reopened)
            }
        }
    }

    @Test func aNarrowerFilterReusesTheRowsThatEstablishedSymmetry() {
        let input = Links()
        let selected = input.undirected().induced(by: [1, 0, 2])
            .orderingOutgoingEdges { id($0) > id($1) }
            .filterEdges { _ in true }
        #expect(selected.exposesBothIncidences)
        let view = selected.memoized().filterEdges { id($0) < 6 }
        #expect(view.edges().map(id) == [2, 4, 1, 1])
        #expect(view.outgoingEdges(of: 1).map(id) == [5, 4, 2, 1, 1])
        #expect(view.incomingEdges(of: 1).map(id) == [3, 5, 0, 0, 4])
        #expect(!input.reopened)
    }
}

extension SinglePassLookupProperties {
    @Test func reversingSelectedRowsKeepsTheOriginalListing() {
        let rows = [[2, 4, 1, 1, 5], [0, 0, 3, 7], [6]]
        for mask in 0 ..< 256 {
            func keep(_ index: Int) -> Bool { mask & (1 << index) != 0 }
            let visible = rows.flatMap { $0.filter(keep) }
            let paired = visible.allSatisfy { keep($0 ^ 1) }
            let listing = paired ? [2, 4, 1, 1, 7].filter(keep) : visible
            for listFirst in [false, true] {
                let input = Links()
                let graph = input.undirected().induced(by: [1, 0, 2])
                    .orderingOutgoingEdges { id($0) > id($1) }
                    .filterEdges { keep(id($0)) }
                    .reversed().memoized()
                if listFirst { #expect(graph.edges().map(id) == listing) }
                for (vertex, row) in zip([1, 0, 2], rows) {
                    let outgoing = graph.outgoingEdges(of: vertex).map(id)
                    let incoming = graph.incomingEdges(of: vertex).map(id)
                    guard outgoing == row.map({ $0 ^ 1 }).filter(keep), incoming == row.filter(keep).sorted(by: >) else {
                        Issue.record("Mask \(mask), vertex \(vertex), outgoing \(outgoing), incoming \(incoming)")
                        return
                    }
                }
                #expect(graph.edges().map(id) == listing)
                #expect(graph.exposesBothIncidences == paired)
                #expect(!input.reopened)
            }
        }
    }
}
