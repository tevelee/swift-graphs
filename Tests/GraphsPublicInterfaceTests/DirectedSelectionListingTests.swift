import Graphs
import Testing

struct DirectedSelectionListingTests {
    @Test(arguments: [false, true], [false, true])
    func aReversedListingSharesIncomingRows(sorted: Bool, listFirst: Bool) {
        let input = FilteredInputTests.SinglePass()
        let selection = input.induced(by: [0, 1])
        func check<G: BidirectionalGraph & EdgeListGraph & EdgeLookupGraph>(_ view: G)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let graph = view.memoized()
            if !listFirst { #expect(graph.edge(from: 1, to: 0) == (sorted ? 1 : 0)) }
            var edges = graph.edges().makeIterator()
            #expect(edges.next() == 0)
            #expect(input.reads == 1)
            #expect(graph.incomingEdges(of: 0) == (sorted ? [3, 1, 0] : [0, 1, 3]))
            #expect(graph.outgoingEdges(of: 0) == [2, 3])
            #expect(Array(IteratorSequence(edges)) == [1, 3, 2])
            #expect(graph.edge(from: 1, to: 0) == (sorted ? 1 : 0))
            #expect(graph.edgeCount == 4)
            #expect(Array(graph.edges()) == [0, 1, 3, 2])
            #expect(input.reads == 3)
        }
        if sorted {
            check(selection.orderingOutgoingEdges(by: >).reversed())
        } else {
            check(selection.reversed())
        }
    }

    @Test(arguments: [false, true])
    func filteringAndSortingAfterReversalKeepOriginalLinks(listFirst: Bool) {
        let input = FilteredInputTests.SinglePass()
        let inner = input.induced(by: [0, 1]).orderingOutgoingEdges(by: >).reversed()
            .filterEdges { $0 != 1 }
            .orderingOutgoingEdges(by: >)
            .memoized(capacity: 1)
        let graph = inner.memoized()
        if listFirst { #expect(Array(graph.edges()) == [0, 3, 2]) }
        #expect(graph.edge(from: 0, to: 0) == 3)
        #expect(graph.outgoingEdges(of: 0) == [3, 2])
        #expect(graph.incomingEdges(of: 0) == [3, 0])
        #expect(graph.outgoingEdges(of: 1) == [0])
        #expect(graph.incomingEdges(of: 1) == [2])
        #expect(Array(graph.edges()) == [0, 3, 2])
        #expect(input.reads == 4)
    }

    @Test func reversingAnIndexedSelectionKeepsTheOriginalListing() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 0)])
            .induced(by: [0, 1, 2]).orderingOutgoingEdges { $0.destination > $1.destination }
            .indexingIncomingEdges().reversed().memoized()
        #expect(graph.outgoingEdges(of: 0).map(\.source) == [1])
        #expect(graph.incomingEdges(of: 0).map(\.destination) == [2, 1])
        #expect(graph.edges().map(\.destination) == [1, 2, 0])
    }

    /// A reversed selection still lists its links from their original sources. A vertex filter then has to
    /// check both ends of a link, because the vertex it is listed under is where the reversed link ends.
    @Test func aVertexFilterAfterReversalHidesLinksFromExcludedSources() {
        let graph = WeightedGraph(vertices: [0, 1, 2], edges: [(1, 0, 1), (0, 2, 1)])
            .induced(by: [0, 1, 2]).reversed().filterVertices { $0 != 2 }
        for view in [graph.memoized(), graph.filterEdges { _ in true }.memoized()] {
            #expect(view.edges().map { view.source(of: $0) } == [0])
            #expect(view.edgeCount == 1)
        }
        #expect(graph.isTree())
    }

    /// Splitting a pair makes a filter list each remaining direction, which it reads in the original order.
    @Test func aSplitPairAfterReversalHidesLinksFromExcludedSources() {
        let selection = WeightedGraph(vertices: [0, 1, 2], edges: [(0, 1, 1), (0, 2, 1)]).undirected()
            .induced(by: [0, 1, 2]).reversed()
            .filterVertices { $0 != 2 }
        let sorted = selection.orderingOutgoingEdges { _, _ in false }.filterEdges { !$0.flipped }
        #expect(sorted.edges().map { sorted.source(of: $0) } == [1])
        #expect(sorted.edgeCount == 1)
        let cached = selection.memoized().filterEdges { !$0.flipped }
        #expect(cached.edges().map { cached.source(of: $0) } == [1])
        #expect(cached.edgeCount == 1)
        #expect(cached.isTree())
    }
}
