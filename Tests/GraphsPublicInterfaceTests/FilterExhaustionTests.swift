import Graphs
import Testing

struct FilterExhaustionTests {
    enum Listing: CaseIterable {
        case vertices, edges, edgePredicate, outgoing, incoming, successors, predecessors, nested
    }

    @MainActor
    @Test func cancelledReplayDoesNotReopenSinglePassVerticesOrProjectedEdges() async throws {
        let input = SinglePassLinks()
        let checked = try input.withTaskCancellation { $0 }
        let view = checked.filterEdges { $0.source < $0.destination }
        // The symmetry check consumes the original vertex listing. A split
        // pair also makes the view project its surviving incidences.
        #expect(!view.exposesBothIncidences)
        #expect(input.listings == 1)

        func check<S: Sequence>(_ values: S, expected: [S.Element]) async where S.Element: Equatable {
            var iterator = values.makeIterator()
            #expect(iterator.next() == expected.first)
            let interrupted = Task { @MainActor in
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(iterator.next() == nil)
            }
            await interrupted.value
            #expect(iterator.next() == nil)
            #expect(Array(values) == expected)
        }

        await check(view.vertices(), expected: [0, 1, 2])
        await check(view.edges(), expected: [.init(source: 0, destination: 1), .init(source: 1, destination: 2)])
        #expect(input.listings == 1)
        #expect(input.rows == [0, 1, 2])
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
        func keep(_: Int) -> Bool {
            checks += 1
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }

        let view = graph.filterVertices(where: keep)
        let checked = try input.filterVertices(where: keep).withTaskCancellation { $0 }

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
            case .edgePredicate:
                let roads = graph.filterEdges { _ in
                    checks += 1
                    if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                await check(roads.edges(), count: 3)
            case .outgoing: await check(view.outgoingEdges(of: 0), count: 2)
            case .incoming: await check(view.incomingEdges(of: 2), count: 2)
            case .successors: await check(checked.successors(of: 0), count: 2)
            case .predecessors: await check(checked.predecessors(of: 2), count: 2)
            case .nested: await check(checked.filterVertices { _ in true }.successors(of: 0), count: 2)
        }
    }
}
