#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct VertexOrderCancellationTests {
        private final class Input: BidirectionalGraph, VertexListGraph {
            var calls: [String] = []
            var stop: String?

            func record(_ event: String) {
                calls.append(event)
                if event == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }

            func vertices() -> [Int] {
                record("vertices")
                return [0, 1, 2]
            }

            // The default degree accessors count these rows. A cancellation
            // while reading one direction must stop before opening the other.
            func outgoingEdges(of vertex: Int) -> [Int] {
                record("outgoing")
                return vertex == 0 ? [1, 2] : []
            }

            func incomingEdges(of vertex: Int) -> [Int] {
                record("incoming")
                return vertex == 0 ? [] : [vertex]
            }

            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? {
                record("destination")
                return edge
            }
        }

        @Test func largestDegreeFirstStopsBetweenTheTwoDirections() async {
            await Task {
                let input = Input()
                input.stop = "incoming"
                let result = try? input.withTaskCancellation { graph in
                    graph.orderVertices(using: .largestDegreeFirst())
                }
                #expect(result == nil)
                #expect(input.calls == ["vertices", "incoming"])
                input.stop = nil
                #expect(input.degree(of: 0) == 2)
                #expect(input.calls.suffix(2) == ["incoming", "outgoing"])
            }.value
        }

        @Test func cancellingTheLastDequeueDiscardsTheOrder() async {
            await Task {
                var graph = AdjacencyList()
                _ = graph.addVertex()
                _ = try? graph.withTaskCancellation { view in
                    let order = view.orderVertices(
                        using: .reverseCuthillMcKee().observing { event in
                            if case .vertexDequeued = event { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                    #expect(order.orderedVertices.isEmpty)
                }
            }.value
        }

        @Test func cancellationBeforeOrderingSkipsBothListings() async {
            await Task {
                let input = Input()
                _ = try? input.withTaskCancellation { graph in
                    withUnsafeCurrentTask { $0?.cancel() }
                    _ = graph.orderVertices(using: .reverseCuthillMcKee())
                    _ = graph.orderVertices(using: .smallestLastVertex())
                }
                #expect(input.calls.isEmpty)
            }.value
        }

        @Test(arguments: ["vertices", "destination", "examine", "dequeue"])
        func reverseCuthillMcKeeStopsWithoutPublishingAPrefix(stop: String) async {
            await Task {
                let input = Input()
                input.stop = stop
                let result = try? input.withTaskCancellation { graph in
                    let order = graph.orderVertices(
                        using: .reverseCuthillMcKee().observing { event in
                            switch event {
                                case .vertexExamined: input.record("examine")
                                case .vertexDequeued: input.record("dequeue")
                                default: input.record("queue")
                            }
                        }
                    )
                    #expect(order.orderedVertices.isEmpty)
                    return order
                }
                #expect(result == nil)
                #expect(input.calls.last == stop && input.calls.filter { $0 == stop }.count == 1)
                #expect(input.orderVertices(using: .reverseCuthillMcKee()).orderedVertices == [2, 0, 1])
            }.value
        }

        @Test(arguments: ["vertices", "incoming", "outgoing", "examine", "remove", "update"])
        func smallestLastStopsWithoutPublishingAPrefix(stop: String) async {
            await Task {
                let input = Input()
                input.stop = stop
                let result = try? input.withTaskCancellation { graph in
                    let order = graph.orderVertices(
                        using: .smallestLastVertex().observing { event in
                            switch event {
                                case .vertexExamined: input.record("examine")
                                case .vertexRemoved: input.record("remove")
                                case .degreeUpdated: input.record("update")
                            }
                        }
                    )
                    #expect(order.orderedVertices.isEmpty)
                    return order
                }
                #expect(result == nil)
                #expect(input.calls.last == stop && input.calls.filter { $0 == stop }.count == 1)
                #expect(input.orderVertices(using: .smallestLastVertex()).orderedVertices == [2, 0, 1])
            }.value
        }
    }
#endif
