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
}
