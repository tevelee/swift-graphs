import Graphs
import Testing

struct SelectedRowReplayTests {
    private final class Input: IncidenceGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        let arcs = [(0, 1), (0, 2), (0, 1), (1, 2), (2, 3), (0, 4)]
        var opened: [Int] = []
        var pulled: [Int] = []

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            defer { opened.append(vertex) }
            let row = opened.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            var iterator = row.makeIterator()
            return AnyIterator {
                guard let edge = iterator.next() else { return nil }
                self.pulled.append(edge)
                return edge
            }
        }

        func edges() -> [Int] { Array(arcs.indices.reversed()) }
        func outDegree(of vertex: Int) -> Int { arcs.count { $0.0 == vertex } }
        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? { arcs[edge].1 }
    }

    @Test(arguments: [false, true])
    func listingResumesAfterAnInterleavedLookup(sorted: Bool) {
        let input = Input()
        let selection = input.induced(by: [0, 1, 2])

        func check<G: IncidenceGraph & EdgeListGraph & EdgeLookupGraph>(_ graph: G)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let cached = graph.memoized()
            var listing = cached.edges().makeIterator()
            #expect(listing.next() == 0)
            #expect(input.pulled == [0])
            #expect(Array(cached.edges().prefix(2)) == [0, 1])
            #expect(input.pulled == [0, 1])
            #expect(cached.edge(from: 0, to: 1) == (sorted ? 2 : 0))
            if !sorted { #expect(input.pulled == [0, 1]) }
            #expect(cached.outgoingEdges(of: 0) == (sorted ? [2, 1, 0] : [0, 1, 2]))
            #expect(Array(IteratorSequence(listing)) == [1, 2, 3])
            #expect(cached.edgeCount == 4)
            #expect(input.opened == [0, 1, 2])
            #expect(input.pulled == [0, 1, 2, 5, 3, 4])
        }

        if sorted { check(selection.orderingOutgoingEdges(by: >)) } else { check(selection) }
    }

    @Test(arguments: [false, true])
    func listingUsesTheSameRowsAsTraversal(listFirst: Bool) {
        let input = Input()
        let cached = input.induced(by: [2, 0, 3, 1]).memoized()
        let listing = cached.edges()
        #expect(input.opened.isEmpty)
        if listFirst {
            #expect(Array(listing.prefix(1)) == [4])
            #expect(input.opened == [2])
        } else {
            #expect(cached.edge(from: 0, to: 1) == 0)
        }
        #expect(Array(listing) == [4, 0, 1, 2, 3])
        #expect(cached.edgeCount == 5)
        #expect(cached.outgoingEdges(of: 0) == [0, 1, 2])
        #expect(cached.reachableVertices(from: 0) == [0, 1, 2, 3])
        #expect(input.opened.sorted() == [0, 1, 2, 3])
    }

    @Test(arguments: [false, true], [false, true])
    func filteringBeforeMemoizationKeepsBothOrders(sorted: Bool, listFirst: Bool) {
        let input = Input()
        let selection = input.induced(by: [0, 1, 2, 3])
        var comparisons = 0

        func check<G: IncidenceGraph & EdgeListGraph>(_ graph: G)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let cached = graph.filterEdges { $0 != 1 }.filterVertices { $0 != 3 }.memoized()
            if listFirst {
                #expect(Array(cached.edges().prefix(1)) == [0])
                #expect(input.pulled == [0])
                #expect(comparisons == 0)
            }
            #expect(cached.edge(from: 0, to: 1) == (sorted ? 2 : 0))
            #expect(Array(cached.edges()) == [0, 2, 3])
            #expect(cached.edgeCount == 3)
            #expect(cached.outgoingEdges(of: 0) == (sorted ? [2, 0] : [0, 2]))
            #expect(input.opened == [0, 1, 2])
        }

        if sorted {
            check(
                selection.orderingOutgoingEdges {
                    comparisons += 1
                    return $0 > $1
                }
            )
        } else {
            check(selection)
        }
    }

    @Test(arguments: [false, true], [false, true])
    func retainedEdgesShareTheListingWithLookupAndTraversal(sorted: Bool, listFirst: Bool) {
        let input = Input()
        let induced = input.induced(by: [0, 1, 2, 3, 4])
        var comparisons = 0

        func check<G: IncidenceGraph<Int, Int> & EdgeListGraph & VertexListGraph>(_ graph: G) {
            let cached = graph.retainingEdges([4, 3, 2, 0, 2]).memoized()
            #expect(input.opened.isEmpty)
            if listFirst {
                #expect(Array(cached.edges().prefix(1)) == [0])
                #expect(input.pulled == [0])
                #expect(comparisons == 0)
            }
            #expect(cached.edge(from: 0, to: 1) == (sorted ? 2 : 0))
            #expect(Array(cached.edges()) == [0, 2, 3, 4])
            #expect(cached.edgeCount == 4)
            #expect(cached.outgoingEdges(of: 0) == (sorted ? [2, 0] : [0, 2]))
            #expect(cached.outDegree(of: 4) == 0)
            #expect(input.opened == [0, 1, 2, 3, 4])
        }

        if sorted {
            check(
                induced.orderingOutgoingEdges {
                    comparisons += 1
                    return $0 > $1
                }
            )
        } else {
            check(induced)
        }
    }

    @Test func retainedPredecessorsListTheSavedRows() throws {
        let input = Input()
        let graph = input.induced(by: [2, 0, 1, 3, 4]).retainingEdges([0, 2, 3, 4])
        let paths = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let result = try #require(paths.predecessorSubgraph(to: 3, in: graph))
        #expect(Array(result.edges()) == [4, 0, 2, 3])
        #expect(Array(result.outgoingEdges(of: 0)) == [0, 2])
        #expect(result.edgeCount == 4)
        #expect(input.opened == [0, 1, 2, 3])
    }

    @Test func sortedTraversalLeavesTheOriginalListingOrder() {
        let input = Input()
        var comparisons = 0
        let cached = input.induced(by: [1, 0, 2]).orderingOutgoingEdges {
            comparisons += 1
            return $0 > $1
        }.memoized()
        #expect(Array(cached.edges()) == [3, 0, 1, 2])
        #expect(comparisons == 0)
        #expect(cached.outgoingEdges(of: 0) == [2, 1, 0])
        #expect(Array(cached.edges()) == [3, 0, 1, 2])
        #expect(input.opened == [1, 0, 2])
    }

    @Test(arguments: [false, true])
    func listingAfterEvictionOrInvalidationReadsTheSourceAgain(invalidate: Bool) {
        let input = Input()
        let cached = input.induced(by: [0, 1, 2]).orderingOutgoingEdges(by: >).memoized(capacity: 1)
        let listing = cached.edges()
        #expect(cached.outgoingEdges(of: 0) == [2, 1, 0])
        if invalidate {
            cached.invalidate()
        } else {
            _ = cached.outgoingEdges(of: 2)
        }
        // The supplier returns an empty row after its first read.
        #expect(Array(listing) == [3])
        #expect(input.opened.filter { $0 == 0 }.count == 2)
    }

    @Test func checkedListingKeepsTheUnsortedInputAfterLookup() throws {
        let input = Input()
        let graph = input.induced(by: [1, 0, 2]).orderingOutgoingEdges(by: >)
        try graph.withTaskCancellation { checked in
            let cached = checked.memoized()
            #expect(cached.edge(from: 0, to: 1) == 2)
            #expect(Array(cached.edges()) == [3, 0, 1, 2])
            #expect(cached.edgeCount == 4)
            #expect(input.opened.sorted() == [0, 1, 2])
        }
    }

    @Test(arguments: [false, true])
    func pairedListingsKeepTheFirstOrientationInSelectionOrder(listFirst: Bool) {
        var base = KeyedGraph<Int, Int, Int>(vertices: 0 ... 2, key: { $0 })
        base.addEdge(from: 0, to: 1, value: 0)
        base.addEdge(from: 0, to: 2, value: 1)
        base.addEdge(from: 0, to: 1, value: 2)
        let selection = base.undirected().induced(by: [0, 1, 2])
        var comparisons = 0
        let cached = selection.orderingOutgoingEdges {
            comparisons += 1
            return base[$0.base] > base[$1.base]
        }.memoized()
        if listFirst {
            #expect(cached.edges().map { base[$0.base] } == [0, 1, 2])
            #expect(comparisons == 0)
        }
        #expect(cached.outgoingEdges(of: 0).map { base[$0.base] } == [2, 1, 0])
        #expect(cached.incomingEdges(of: 0).map { base[$0.base] } == [0, 1, 2])
        #expect(Array(cached.edges()) == Array(selection.edges()))
        #expect(cached.edgeCount == 3)
    }

    @Test func sortedFillChecksEachPairedIncidenceInInputOrder() {
        var base = KeyedGraph<Int, Int, Int>(vertices: 0 ... 3, key: { $0 })
        base.addEdge(from: 0, to: 1, value: 0)
        base.addEdge(from: 0, to: 3, value: 1)
        base.addEdge(from: 0, to: 1, value: 2)
        base.addEdge(from: 2, to: 0, value: 3)
        base.addEdge(from: 2, to: 0, value: 4)
        var inspected: [Int] = []
        let cached = base.undirected().filterEdges { edge in
            let value = base[edge.base]
            inspected.append(value)
            return value != 3
        }.induced(by: [0, 1, 2]).orderingOutgoingEdges { base[$0.base] > base[$1.base] }.memoized()

        for _ in 0 ..< 2 {
            inspected = []
            #expect(cached.outDegree(of: 3) == 0)
            #expect(inspected.isEmpty)
            #expect(cached.outDegree(of: 0) == 3)
            #expect(cached.outgoingEdges(of: 0).map { base[$0.base] } == [4, 2, 0])
            #expect(inspected == [0, 1, 2, 3, 4])
            #expect(cached.incomingEdges(of: 0).map { base[$0.base] } == [0, 2, 4])
            cached.invalidate()
        }
    }

    @Test func sortedPairedRowsPreserveAnEarlierListingWhenRefilled() {
        var base = KeyedGraph<Int, Int, Int>(vertices: 0 ... 2, key: { $0 })
        base.addEdge(from: 0, to: 1, value: 0)
        base.addEdge(from: 0, to: 2, value: 1)
        base.addEdge(from: 0, to: 1, value: 2)
        let selection = base.undirected().induced(by: [0, 1, 2])
        let first = selection.orderingOutgoingEdges { base[$0.base] > base[$1.base] }
        let cached = first.orderingOutgoingEdges { _, _ in false }.memoized()
        for _ in 0 ..< 2 {
            #expect(cached.outgoingEdges(of: 0).map { base[$0.base] } == [2, 1, 0])
            #expect(cached.incomingEdges(of: 0).map { base[$0.base] } == [0, 1, 2])
            #expect(cached.edges().map { base[$0.base] } == [0, 1, 2])
            cached.invalidate()
        }
    }

    @Test func aFilteredPairedListingDoesNotRunTheOutgoingSort() {
        var base = KeyedGraph<Int, Int, Int>(vertices: 0 ... 2, key: { $0 })
        base.addEdge(from: 0, to: 1, value: 0)
        base.addEdge(from: 0, to: 2, value: 1)
        base.addEdge(from: 0, to: 1, value: 2)
        var comparisons = 0
        let cached = base.undirected().induced(by: [0, 1, 2]).orderingOutgoingEdges {
            comparisons += 1
            return base[$0.base] > base[$1.base]
        }.filterEdges { base[$0.base] != 1 }.memoized()
        #expect(cached.edges().map { base[$0.base] } == [0, 2])
        #expect(comparisons == 0)
        #expect(cached.outgoingEdges(of: 0).map { base[$0.base] } == [2, 0])
        #expect(cached.incomingEdges(of: 0).map { base[$0.base] } == [0, 2])
    }

    @Test func aSeparateEdgeListKeepsItsOwnOrder() {
        let input = Input()
        let cached = input.memoized()
        #expect(cached.edges() == [5, 4, 3, 2, 1, 0])
        #expect(cached.edgeCount == 6)
        let retained = input.retainingEdges([0, 3, 2]).memoized()
        #expect(Array(retained.edges()) == [3, 2, 0])
        #expect(retained.edgeCount == 3)
        #expect(input.opened.isEmpty)
    }
}

extension SelectedRowReplayTests {
    @Test(arguments: [false, true])
    func nestedListingKeepsItsCursorAfterInnerEviction(evict: Bool) {
        let input = Input()
        let inner = input.induced(by: [0, 1, 2]).memoized(capacity: 1)
        let outer = inner.memoized()
        var iterator = outer.edges().makeIterator()
        #expect(iterator.next() == 0)
        #expect(input.pulled == [0])
        if evict {
            #expect(inner.outgoingEdges(of: 2).isEmpty)
        } else {
            #expect(inner.edge(from: 0, to: 1) == 0)
        }
        #expect(outer.edge(from: 0, to: 2) == 1)
        #expect(input.pulled == (evict ? [0, 4, 1] : [0, 1]))
        #expect(iterator.next() == 1)
        #expect(outer.outgoingEdges(of: 0) == [0, 1, 2])
        #expect(iterator.next() == 2)
        #expect(input.opened == (evict ? [0, 2] : [0]))
        #expect(input.pulled == (evict ? [0, 4, 1, 2, 5] : [0, 1, 2, 5]))
    }
}
