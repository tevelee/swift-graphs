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

    @Test(arguments: [false, true])
    func wrappingAnOrderedViewStopsAtTheCancellingComparison(neighbors: Bool) async {
        await Task {
            let probe = Probe()
            let graph = InlineGraph(edges: [(0, 3), (0, 1), (0, 2), (0, 1)])
            let ordered = graph.orderingOutgoingEdges { _, _ in
                probe.cancel()
                return false
            }
            let finished: Void? = try? ordered.withTaskCancellation { view in
                if neighbors {
                    #expect(Array(view.adjacentVertices(of: 0)).isEmpty)
                } else {
                    #expect(Array(view.outgoingEdges(of: 0)).isEmpty)
                }
                #expect(probe.calls == 1)
                #expect(Array(view.base.successors(of: 0)) == [3, 1, 2, 1])
            }
            #expect(finished == nil)
        }.value
    }

    @Test func wrappingAnOrderedViewStopsWhileCollectingItsInput() async {
        await Task {
            var inspected: [Int] = []
            var comparisons = 0
            let graph = InlineGraph(edges: [(0, 3), (0, 1), (0, 2), (0, 4)])
            let ordered = graph.filterEdges { edge in
                inspected.append(edge.destination)
                if edge.destination == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return edge.destination == 3
            }.orderingOutgoingEdges { _, _ in
                comparisons += 1
                return false
            }
            let finished: Void? = try? ordered.withTaskCancellation { view in
                #expect(view.edges(from: 0, to: 3).isEmpty)
            }
            #expect(finished == nil)
            #expect(inspected == [3, 1])
            #expect(comparisons == 0)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        private static func graph() -> AdjacencyList {
            var graph = AdjacencyList()
            let vertices = (0 ..< 5).map { _ in graph.addVertex() }
            for vertex in vertices.dropFirst() { graph.addEdge(from: vertices[0], to: vertex) }
            return graph
        }

        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(ObjectIdentifier(self))
            }
        }

        @Test func completedOrderingIndexesTheFirstVisit() throws {
            let visits = [2, 0, 2, 1]
            let graph = LazyIncidenceGraph { (_: Int) -> [Int] in [] }
                .withVertices(visits).indexingIncomingEdges()
            let order = try graph.withTaskCancellation { $0.vertexOrder(using: .sorted { _, _ in false }) }
            #expect(order.orderedVertices == visits)
            #expect(order.vertexPositions == [2: 0, 0: 1, 1: 3])
        }

        @Test(arguments: [0, 2])
        func cancellationWhileIndexingTheSortedVertices(stop: Int) async throws {
            try await Task {
                let vertices = [Vertex(), Vertex(), Vertex()]
                let graph = LazyIncidenceGraph { (_: Vertex) -> [Vertex] in [] }
                    .withVertices(vertices).indexingIncomingEdges()
                let checked = try graph.withTaskCancellation { $0 }
                var lateHashes = 0
                vertices[stop].onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                for vertex in vertices.dropFirst(stop + 1) {
                    vertex.onHash = { lateHashes += 1 }
                }

                let order = checked.vertexOrder(using: .sorted { _, _ in false })
                #expect(Task.isCancelled)
                #expect(lateHashes == 0)
                #expect(order.orderedVertices.isEmpty)
                #expect(order.vertexPositions.isEmpty)

                let ordinary = graph.vertexOrder(using: .sorted { _, _ in false })
                #expect(ordinary.orderedVertices == vertices)
                #expect(ordinary.position(of: vertices[2]) == 2)
            }.value
        }

        @Test func sortedVerticesStopAtTheCancellingComparator() async {
            await Task {
                let probe = Probe()
                _ = try? Self.graph().withTaskCancellation { graph in
                    let order = graph.vertexOrder(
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
                    let order = graph.vertexOrder(using: .largestDegreeFirst().observing { _ in probe.cancel() })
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
                    view.coloring(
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
                            return graph.coloring(
                                using: .dsatur().breakingTies { _, _ in
                                    probe.cancel()
                                    return false
                                }.observing { _ in probe.cancel() }
                            )
                        case "saturation":
                            return graph.coloring(using: .dsatur().observing { _ in probe.cancel() })
                        case "classes":
                            return graph.coloring(using: .welshPowell().observing { _ in probe.cancel() })
                        case "ordered":
                            return graph.coloring(using: .greedy().ordered(by: { _, _ in false }).observing { _ in probe.cancel() })
                        default:
                            return graph.coloring(using: .greedy().observing(.edgeExamined) { _ in probe.cancel() })
                    }
                }
                #expect(result == nil)
                #expect(probe.calls == 1)
                #expect(Self.graph().coloring().colorCount == 2)
            }.value
        }
    #endif
}
