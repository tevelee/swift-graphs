#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    struct PlanarityCancellationTests {
        typealias Input = SinglePassPlanarityTests.Input
        typealias View = CancellableGraphView<Input>

        enum Operation: CaseIterable {
            case decision, euler, bound, embedding, drawing, composed

            func run(_ graph: View, record: @escaping () -> Void) {
                switch self {
                    case .decision: _ = graph.isPlanar(using: .leftRight().observing { _ in record() })
                    case .euler: _ = graph.isPlanar(using: .eulerFormula().observing { _ in record() })
                    case .bound: _ = graph.satisfiesPlanarEdgeBound()
                    case .embedding: _ = graph.planarEmbedding(using: .leftRight().observing { _ in record() })
                    case .drawing: _ = graph.planarDrawing(using: .chrobakPayne().observing { _ in record() })
                    case .composed:
                        let embedding = LeftRightPlanarEmbedding<View>().observing { _ in record() }
                        _ = graph.planarDrawing(using: .chrobakPayne().embedding(using: embedding).observing { _ in record() })
                }
            }
        }

        @Test(arguments: Operation.allCases)
        func cancellingAnEndpointStopsReadsAndResultEvents(operation: Operation) async {
            await Task {
                let input = Input(6, SinglePassPlanarityTests.complete)
                input.onSource = { withUnsafeCurrentTask { $0?.cancel() } }
                var lateEvents = 0
                let result = try? input.withTaskCancellation { graph in
                    operation.run(graph) { if Task.isCancelled { lateEvents += 1 } }
                    return true
                }
                #expect(result == nil)
                #expect(input.sources == [0] && input.destinations.isEmpty)
                #expect(input.vertexReads == 1 && input.edgeReads == 1)
                #expect(lateEvents == 0)
                // Opting in is local to the view.
                #expect(!Input(6, SinglePassPlanarityTests.complete).isPlanar())
            }.value
        }

        @Test(arguments: [Operation.decision, .embedding, .drawing, .composed])
        func cancellingTheStartSkipsTheEdgeList(operation: Operation) async {
            await Task {
                let input = Input(6, SinglePassPlanarityTests.complete)
                var events = 0
                let result = try? input.withTaskCancellation { graph in
                    operation.run(graph) {
                        events += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                    return true
                }
                #expect(result == nil && events == 1)
                #expect(input.edgeReads == 0)
                #expect(input.vertexReads == (operation == .decision ? 1 : 0))
            }.value
        }
    }
#endif
