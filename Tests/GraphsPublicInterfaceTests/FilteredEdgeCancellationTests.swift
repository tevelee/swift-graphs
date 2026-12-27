import Graphs
import Testing

struct FilteredEdgeCancellationTests {
    private final class Routes: BidirectionalGraph, EdgeLookupGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened = 0
        var pulled: [Int] = []
        var cancelAt: Int?

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            opened += 1
            var iterator = (0 ..< 6).makeIterator()
            return AnyIterator { [self] in
                guard opened == 1, vertex == 0, let edge = iterator.next() else { return nil }
                pulled.append(edge)
                if edge == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
                return edge
            }
        }

        // The index prefers the last edge. Filtered lookup follows the outgoing row instead.
        func edge(from source: Int, to destination: Int) -> Int? {
            guard source == 0 else { return nil }
            if destination == 1 { return 5 }
            return destination == 2 ? 3 : nil
        }

        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 6 : 0 }
        func incomingEdges(of vertex: Int) -> [Int] { vertex == 1 ? [5, 4] : [] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { edge < 4 ? 2 : 1 }
    }

    @Test(arguments: [false, true])
    func cancellingAnOrderedLookupRetainsTheOriginalRow(reversed: Bool) async {
        await Task {
            let input = Routes()
            var comparisons = 0
            let ordered = input.orderingOutgoingEdges { left, right in
                comparisons += 1
                if comparisons == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return left > right
            }

            func check<G: EdgeLookupGraph>(_ graph: G, from source: Int, to destination: Int)
            where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
                let completed: Void? = try? graph.withTaskCancellation { checked in
                    #expect(checked.edge(from: source, to: destination) == nil)
                }
                #expect(completed == nil)
                #expect(comparisons == 1)
                #expect(graph.edge(from: source, to: destination) == 5)
                let finished = comparisons
                #expect(finished > 1)
                #expect(graph.edge(from: source, to: destination) == 5)
                #expect(comparisons == finished)
                #expect(input.opened == 1)
            }
            if reversed {
                check(ordered.reversed().memoized(capacity: 1), from: 1, to: 0)
            } else {
                check(ordered.memoized(), from: 0, to: 1)
            }
        }.value
    }

    @Test(arguments: [0, 2, 5])
    func cancellingAnOrderedLookupWhileReadingKeepsThePrefix(stop: Int) async {
        await Task {
            let input = Routes()
            input.cancelAt = stop
            let graph = input.orderingOutgoingEdges(by: >).memoized()
            let completed: Void? = try? graph.withTaskCancellation { checked in
                #expect(checked.edge(from: 0, to: 1) == nil)
            }
            #expect(completed == nil)
            #expect(input.pulled == Array(0 ... stop))
            #expect(graph.outgoingEdges(of: 0) == [5, 4, 3, 2, 1, 0])
            #expect(graph.edge(from: 0, to: 1) == 5)
            #expect(input.opened == 1)
            #expect(input.pulled == Array(0 ... 5))
        }.value
    }

    @Test func cancellingAnOrderedLookupStopsBeforeTheNextEndpoint() async {
        await Task {
            let input = FilteredLookupTests.Rows()
            input.cancelAt = 1
            let ordered = input.orderingOutgoingEdges { _, _ in false }
            let completed: Void? = try? ordered.withTaskCancellation { checked in
                #expect(checked.edge(from: 0, to: 2) == nil)
            }
            #expect(completed == nil)
            #expect(input.destinations == [0, 1])
        }.value
    }

    @Test func reversalKeepsTheOriginalLookupOrder() throws {
        let input = Routes()
        try input.reversed().withTaskCancellation { graph in
            #expect(graph.edge(from: 1, to: 0) == 5)
            #expect(input.opened == 0)
        }
        try input.filterEdges { _ in true }.reversed().withTaskCancellation { graph in
            #expect(graph.edge(from: 1, to: 0) == 4)
            #expect(input.pulled == [0, 1, 2, 3, 4])
        }
    }

    @Test(arguments: [false, true])
    func cancellingAnEndpointReadStopsAnExistingSelection(induced: Bool) async {
        await Task {
            let input = FilteredLookupTests.Rows()
            input.cancelAt = 1
            func check<G: EdgeLookupGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
                let completed: Void? = try? graph.withTaskCancellation { checked in
                    #expect(checked.edge(from: 0, to: 2) == nil)
                }
                #expect(completed == nil)
                #expect(input.destinations == [0, 1])
            }
            if induced {
                check(input.induced(by: [0, 1, 2]))
            } else {
                check(input.retainingEdges([0, 1, 2, 3]))
            }
        }.value
    }

    @Test(arguments: [false, true])
    func cancellingARejectedCandidateStopsTheOriginalRow(cached: Bool) async {
        await Task {
            let input = Routes()
            let view = input.filterEdges { edge in
                if edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return edge != 1
            }.reversed()

            func check<G: EdgeLookupGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
                let completed: Void? = try? graph.withTaskCancellation { checked in
                    #expect(checked.edge(from: 1, to: 0) == nil)
                }
                #expect(completed == nil)
                #expect(input.pulled == [0, 1])
            }
            if cached {
                let cache = view.memoized()
                check(cache)
                // A plain lookup in the same task can finish the saved row.
                #expect(cache.edge(from: 1, to: 0) == 4)
                #expect(input.pulled == [0, 1, 2, 3, 4])
                #expect(input.opened == 1)
            } else {
                check(view)
            }
        }.value
    }

    @Test func cancellingTheSourceCheckDoesNotRequestTheRow() async {
        await Task {
            let input = Routes()
            var tested: [Int] = []
            let view = input.filterVertices { vertex in
                tested.append(vertex)
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            let completed: Void? = try? view.withTaskCancellation { checked in
                #expect(checked.edge(from: 0, to: 1) == nil)
            }
            #expect(completed == nil)
            #expect(tested == [0])
            #expect(input.opened == 0)
        }.value
    }
}
