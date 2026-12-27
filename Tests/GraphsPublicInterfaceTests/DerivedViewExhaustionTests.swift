import Graphs
import Testing

struct DerivedViewExhaustionTests {
    private typealias Input = WeightedGraph<Int, UInt>
    private var input: Input {
        Input {
            (0, 1, 1)
            (0, 2, 1)
            (1, 3, 1)
            (2, 4, 1)
        }
    }

    enum Listing: CaseIterable {
        case induced
        #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
            case complement, complementRow, lateComplementRow, complementIncoming, selectedComplement, selectedComplementRow
        #endif
    }

    @MainActor
    @Test(arguments: Listing.allCases)
    func interruptedListingStaysFinished(_ listing: Listing) async throws {
        let graph = try input.withTaskCancellation { $0 }
        let selected = graph.induced(by: 0 ..< 5)

        func check<S: Sequence>(_ values: S, count: Int) async {
            for prefix in 0 ..< count {
                var iterator = values.makeIterator()
                for _ in 0 ..< prefix { #expect(iterator.next() != nil) }
                await Task { @MainActor in
                    withUnsafeCurrentTask { $0?.cancel() }
                    #expect(iterator.next() == nil)
                }.value
                #expect(iterator.next() == nil, "Resumed after \(prefix) elements")
            }
            #expect(Array(values).count == count)
        }

        // The complement contains 5 * 4 ordered pairs minus the four original edges.
        switch listing {
            case .induced: await check(selected.edges(), count: 4)
            #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
                case .complement: await check(graph.complement().edges(), count: 16)
                case .complementRow: await check(graph.complement().outgoingEdges(of: 0), count: 2)
                // The iterator holds the vertices listed ahead of this source.
                case .lateComplementRow: await check(graph.complement().outgoingEdges(of: 3), count: 4)
                case .complementIncoming: await check(graph.complement().incomingEdges(of: 3), count: 3)
                case .selectedComplement: await check(selected.complement().edges(), count: 16)
                case .selectedComplementRow: await check(selected.complement().outgoingEdges(of: 0), count: 2)
            #endif
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @MainActor
        @Test(arguments: [false, true], [false, true])
        func interruptedExpansionStaysFinished(buffered: Bool, duringTransition: Bool) async throws {
            let graph = try input.withTaskCancellation { $0 }
            func check<G: IncidenceGraph>(_ base: G) async where G.VertexDescriptor == Int {
                var interrupt = false
                var transitions = 0
                let expanded = base.expanded(initialState: 0) { state, _ in
                    transitions += 1
                    if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                    return state + 1
                }
                let row = expanded.outgoingEdges(of: expanded.start(at: 0))
                // Both tasks must advance the same cursor behind the opaque row type.
                let iterator = AnyIterator(row.makeIterator())
                await Task { @MainActor in
                    interrupt = duringTransition
                    if !interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                    #expect(iterator.next() == nil)
                    #expect(Task.isCancelled)
                    interrupt = false
                }.value
                #expect(iterator.next() == nil)
                #expect(transitions == (duringTransition ? 1 : 0))
                #expect(row.map(\.destination.vertex) == [1, 2])
            }
            if buffered {
                await check(graph.memoized())
            } else {
                await check(graph)
            }
        }
    #endif
}
