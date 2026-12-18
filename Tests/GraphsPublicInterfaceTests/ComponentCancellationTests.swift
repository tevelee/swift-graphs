#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ComponentCancellationTests {
        @Test(arguments: [false, true])
        func unionFindStopsBeforePublishingIncompleteGroups(cancelAfterFirstGroup: Bool) async {
            await Task {
                let graph = InlineGraph(vertices: 0 ..< 4) { $0 == 0 ? [1] : [] }
                var groups: [[Int]] = []
                let result = try? graph.withTaskCancellation { view in
                    UnionFindConnectedComponents(on: view).connectedComponents(
                        observation: .init { event in
                            switch event {
                                case .vertexDiscovered where !cancelAfterFirstGroup:
                                    withUnsafeCurrentTask { $0?.cancel() }
                                case .componentFinished(let vertices):
                                    groups.append(vertices)
                                    if cancelAfterFirstGroup { withUnsafeCurrentTask { $0?.cancel() } }
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(groups == (cancelAfterFirstGroup ? [[0, 1]] : []))
            }.value
        }

        @Test(arguments: [false, true])
        func kosarajuStopsInEitherPass(secondPass: Bool) async {
            await Task {
                var graph = AdjacencyList()
                let a = graph.addVertex()
                let b = graph.addVertex()
                graph.addVertex()
                graph.addEdge(from: a, to: b)
                graph.addEdge(from: b, to: a)
                var starts = 0
                var finishes = 0
                var finishedVertices = 0
                let result = try? graph.withTaskCancellation { view in
                    Kosaraju(on: view).stronglyConnectedComponents(
                        observation: .init { event in
                            switch event {
                                case .vertexFinished:
                                    finishedVertices += 1
                                    if !secondPass { withUnsafeCurrentTask { $0?.cancel() } }
                                case .componentStarted:
                                    starts += 1
                                    if secondPass { withUnsafeCurrentTask { $0?.cancel() } }
                                case .componentFinished: finishes += 1
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(starts == (secondPass ? 1 : 0))
                #expect(finishes == 0)
                #expect(finishedVertices == (secondPass ? 3 : 1))
            }.value
        }

        @Test func kosarajuDoesNotDescendThroughAnInterruptedEdgeBatch() async {
            await Task {
                var graph = AdjacencyList()
                let source = graph.addVertex()
                let target = graph.addVertex()
                graph.addEdge(from: source, to: target)
                var discoveries = 0
                let result = try? graph.withTaskCancellation { view in
                    Kosaraju(on: view).stronglyConnectedComponents(
                        observation: .init { event in
                            switch event {
                                case .vertexDiscovered: discoveries += 1
                                case .edgeExamined: withUnsafeCurrentTask { $0?.cancel() }
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(discoveries == 1)
            }.value
        }

        @Test func weakDFSStopsReadingIndexedIncomingEdges() async {
            await Task {
                // DFS saves the reverse incidences before visiting the first root.
                let graph = InlineGraph(vertices: 0 ..< 8) { $0 == 0 ? [] : [0] }
                var examined = 0
                var discovered = 0
                let result = try? graph.withTaskCancellation { view in
                    Array(
                        view.weakComponentSequence().observing { event in
                            switch event {
                                case .vertexDiscovered: discovered += 1
                                case .edgeExamined:
                                    examined += 1
                                    withUnsafeCurrentTask { $0?.cancel() }
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(examined == 1)
                #expect(discovered == 1)
            }.value
        }

        @Test func cancelledTaskStillFinishesComponentsWithoutOptingIn() async {
            await Task {
                var graph = AdjacencyList()
                let a = graph.addVertex()
                let b = graph.addVertex()
                graph.addEdge(from: a, to: b)
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(graph.connectedComponents(using: .unionFind()).componentCount == 1)
                #expect(graph.connectedComponents(using: .dfs()).componentCount == 1)
                #expect(graph.stronglyConnectedComponents(using: .kosaraju()).componentCount == 2)
            }.value
        }
    }
#endif
