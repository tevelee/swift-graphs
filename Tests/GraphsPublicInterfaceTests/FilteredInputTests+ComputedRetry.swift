import Graphs
import Testing

extension FilteredInputTests {
    private enum Toll: VertexProperty { static let defaultValue = 0 }

    private static func unused<G>(_ descriptor: Int, _ graph: G) -> Int {
        Issue.record("Reading incidences should not compute a property")
        return 0
    }

    @MainActor
    @Test(arguments: [false, true], [false, true])
    func computedPropertiesPreserveBothInterruptedInputs(incomingFirst: Bool, selectFirst: Bool) async throws {
        let input = SinglePass()
        var stop: Int?
        let filtered = try input.withTaskCancellation { graph in
            graph.filterEdges { edge in
                if edge == stop { withUnsafeCurrentTask { $0?.cancel() } }
                return edge != 1
            }
        }

        @MainActor func exercise<G: BidirectionalGraph & EdgeLookupGraph>(_ graph: G) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            func row(incoming: Bool) -> [Int] {
                incoming ? Array(graph.incomingEdges(of: 0)) : Array(graph.outgoingEdges(of: 0))
            }
            for incoming in [incomingFirst, !incomingFirst] {
                stop = incoming ? 3 : 1
                await Task { @MainActor in
                    #expect(row(incoming: incoming).isEmpty)
                    #expect(Task.isCancelled)
                }.value
            }
            stop = nil
            #expect(graph.edge(from: 0, to: 1) == 0)
            #expect(row(incoming: false) == [0, 3])
            #expect(row(incoming: true) == [2, 3])
            #expect(input.reads == 2)
        }

        if selectFirst {
            let graph = filtered.induced(by: [0, 1])
                .withEdgeProperty(for: Fee.self, Self.unused)
                .withVertexProperty(for: Toll.self, Self.unused)
            await exercise(graph.memoized(capacity: 1))
        } else {
            let graph =
                filtered
                .withVertexProperty(for: Toll.self, Self.unused)
                .withEdgeProperty(for: Fee.self, Self.unused)
            await exercise(graph.induced(by: [0, 1]).memoized(capacity: 1))
        }
    }
}
