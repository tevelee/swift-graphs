import Graphs
import Testing

struct FilterExhaustionTests {
    enum Listing: CaseIterable {
        case vertices, edges, explicitEdges, outgoing, incoming
    }

    @MainActor
    @Test(arguments: Listing.allCases, [false, true])
    func interruptedFilterStaysFinished(_ listing: Listing, duringPredicate: Bool) async throws {
        let input = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 2, 1)
            (1, 2, 1)
        }
        let graph = try input.withTaskCancellation { $0 }
        var interrupt = false
        var checks = 0
        let view = graph.filterVertices { _ in
            checks += 1
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }

        func check<S: Sequence>(_ values: S, count: Int) async {
            var iterator = values.makeIterator()
            let cancelled = Task { @MainActor in
                interrupt = duringPredicate
                if !interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                #expect(iterator.next() == nil)
                #expect(Task.isCancelled)
                interrupt = false
            }
            await cancelled.value

            let before = checks
            #expect(iterator.next() == nil)
            #expect(checks == before)
            #expect(Array(values).count == count)
        }

        switch listing {
            case .vertices: await check(view.vertices(), count: 3)
            case .edges: await check(view.edges(), count: 3)
            case .explicitEdges:
                let edges = FilteredGraphView<CancellableGraphView<WeightedGraph<Int, UInt>>>.Edges(baseEdges: graph.edges()) { _ in
                    checks += 1
                    if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                await check(edges, count: 3)
            case .outgoing: await check(view.outgoingEdges(of: 0), count: 2)
            case .incoming: await check(view.incomingEdges(of: 2), count: 2)
        }
    }
}
