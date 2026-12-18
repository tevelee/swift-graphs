import Graphs
import Testing

struct OrderingCancellationTests {
    private final class Probe {
        var calls = 0

        func cancel() {
            calls += 1
            withUnsafeCurrentTask { $0?.cancel() }
        }
    }

    @Test func aCancelledComparisonDiscardsTheBufferedRow() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 3), (0, 1), (0, 2), (0, 1)])
            let probe = Probe()
            let count = try? graph.withTaskCancellation { view in
                let ordered = view.orderingOutgoingEdges { _, _ in
                    probe.cancel()
                    return false
                }
                let row = ordered.outgoingEdges(of: 0)
                #expect(row.isEmpty)
                return row.count
            }
            #expect(count == nil)
            #expect(probe.calls == 1)

            // The same task can still sort ordinary rows, including ties.
            let ordinary = graph.orderingOutgoingEdges { _, _ in false }
            #expect(Array(ordinary.successors(of: 0)) == [3, 1, 2, 1])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        private static func graph() -> AdjacencyList {
            var graph = AdjacencyList()
            let vertices = (0 ..< 5).map { _ in graph.addVertex() }
            for vertex in vertices.dropFirst() { graph.addEdge(from: vertices[0], to: vertex) }
            return graph
        }

        @Test func sortedVerticesStopAtTheCancellingComparator() async {
            await Task {
                let probe = Probe()
                _ = try? Self.graph().withTaskCancellation { graph in
                    let order = graph.orderVertices(
                        using: .sorted { _, _ in
                            probe.cancel()
                            return false
                        }.observing { _ in probe.cancel() }
                    )
                    #expect(order.orderedVertices.isEmpty)
                }
                #expect(probe.calls == 1)
            }.value
        }

        @Test func degreeOrderingStopsAtTheCancellingObserver() async {
            await Task {
                let probe = Probe()
                _ = try? Self.graph().withTaskCancellation { graph in
                    let order = graph.orderVertices(using: .largestDegreeFirst().observing { _ in probe.cancel() })
                    #expect(order.orderedVertices.isEmpty)
                }
                #expect(probe.calls == 1)
            }.value
        }

        @Test func cancellingACandidateVisitStopsBeforeWritingItsColor() async {
            await Task {
                let probe = Probe()
                // Both sources can share a color. Cancel while examining the second source.
                var colors = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                let graph = InlineGraph(edges: [(0, 1), (2, 3)])
                _ = try? graph.withTaskCancellation { view in
                    view.colorGraph(
                        storingIn: &colors,
                        using: .welshPowell().observing(.edgeExamined) { _ in probe.cancel() }
                    )
                }
                #expect(probe.calls == 1)
                #expect(graph.vertices().compactMap { colors[$0] } == [0])
            }.value
        }

        @Test(arguments: ["ties", "saturation", "classes", "ordered", "edges"])
        func coloringStopsAtTheCancellingCallback(stage: String) async {
            await Task {
                let probe = Probe()
                let result = try? Self.graph().withTaskCancellation { graph in
                    switch stage {
                        case "ties":
                            return graph.colorGraph(
                                using: .dsatur().breakingTies { _, _ in
                                    probe.cancel()
                                    return false
                                }.observing { _ in probe.cancel() }
                            )
                        case "saturation":
                            return graph.colorGraph(using: .dsatur().observing { _ in probe.cancel() })
                        case "classes":
                            return graph.colorGraph(using: .welshPowell().observing { _ in probe.cancel() })
                        case "ordered":
                            return graph.colorGraph(using: .greedy().ordered(by: { _, _ in false }).observing { _ in probe.cancel() })
                        default:
                            return graph.colorGraph(using: .greedy().observing(.edgeExamined) { _ in probe.cancel() })
                    }
                }
                #expect(result == nil)
                #expect(probe.calls == 1)
                #expect(Self.graph().colorGraph().colorCount == 2)
            }.value
        }
    #endif
}
