#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowCancellationTests {
        enum Method: CaseIterable, Sendable {
            case breadthFirst, depthFirst, edmondsKarp, dinic
        }

        private struct Output: MutablePropertyMap {
            var values: [SimpleEdge<Int>: Int] = [:]
            var writes = 0
            var cancelOnWrite = false
            var cancelOnRead = false

            subscript(edge: SimpleEdge<Int>) -> Int {
                get {
                    if cancelOnRead { withUnsafeCurrentTask { $0?.cancel() } }
                    return values[edge] ?? -1
                }
                set {
                    writes += 1
                    values[edge] = newValue
                    if cancelOnWrite { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }
        }

        private static func run<G: IncidenceGraph<Int, SimpleEdge<Int>> & VertexListGraph & EdgeListGraph>(
            _ method: Method,
            in graph: G,
            output: inout Output,
            step: @escaping () -> Void
        ) -> Int {
            let capacity = CostDefinition<G, Int>.uniform(1)
            func solve<A: MaxFlowAlgorithm<G, Int>>(_ algorithm: A) -> Int {
                graph.maximumFlow(from: 0, to: 3, storingEdgeFlowsIn: &output, using: algorithm.observing { _ in step() })
            }
            switch method {
                case .breadthFirst: return solve(.fordFulkerson(capacity: capacity))
                case .depthFirst: return solve(FordFulkerson(capacity: capacity).augmentingPaths(using: .dfs()))
                case .edmondsKarp: return solve(.edmondsKarp(capacity: capacity))
                case .dinic: return solve(.dinic(capacity: capacity))
            }
        }

        private static func network() -> InlineGraph<Int, SimpleEdge<Int>> {
            InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (2, 1)])
        }

        @Test(arguments: Method.allCases)
        func cancellationAtAnyEventStopsTheSearchBeforeWritingResults(_ method: Method) async {
            var count = 0
            var output = Output()
            let total = Self.run(method, in: Self.network(), output: &output) { count += 1 }
            #expect(total == 2 && count > 0)
            for stop in 0 ..< count {
                await Task {
                    var output = Output()
                    var seen = 0
                    let result = try? Self.network().withTaskCancellation { graph in
                        Self.run(method, in: graph, output: &output) {
                            seen += 1
                            if seen == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                    #expect(result == nil)
                    #expect(seen == stop + 1, "cancelled at event \(stop + 1)")
                    #expect(output.writes == 0, "cancelled at event \(stop + 1)")
                }.value
            }
        }

        @Test(arguments: Method.allCases)
        func outputCancellationStopsAtTheFirstWrite(_ method: Method) async {
            await Task {
                var output = Output(cancelOnWrite: true)
                let result = try? Self.network().withTaskCancellation { graph in
                    Self.run(method, in: graph, output: &output) {}
                }
                #expect(result == nil)
                #expect(output.writes == 1)
            }.value
        }

        @Test(arguments: Method.allCases)
        func cancellingWhileReadingTheMapPreventsTheFollowingWrite(_ method: Method) async {
            await Task {
                var output = Output(cancelOnRead: true)
                let result = try? Self.network().withTaskCancellation { graph in
                    Self.run(method, in: graph, output: &output) {}
                }
                #expect(result == nil)
                #expect(output.writes == 5)
                #expect(output.values.values.allSatisfy { $0 == 0 })
            }.value
        }

        @Test(arguments: [1, 2, 3, 5])
        func minimumCostFlowStopsAtSearchAugmentationAndUpdateEvents(stop: Int) async {
            await Task {
                var events = 0
                let result = try? Self.network().withTaskCancellation { graph in
                    graph.minimumCostFlow(
                        from: 0,
                        to: 3,
                        using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .uniform(1)).observing { _ in
                            events += 1
                            if events == stop { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                }
                #expect(result == nil)
                #expect(events == stop)
            }.value
        }

        @Test func cancelledPreparationStopsReadingUnitCosts() async {
            await Task {
                var reads = 0
                let result = try? Self.network().withTaskCancellation { graph in
                    graph.minimumCostFlow(
                        from: 0,
                        to: 3,
                        capacity: .uniform(1),
                        unitCost: .edge { _ in
                            reads += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                            return 1
                        }
                    )
                }
                #expect(result == nil)
                #expect(reads == 1)
            }.value
        }

        @Test(arguments: Method.allCases)
        func aPlainGraphFinishesEvenInACancelledTask(_ method: Method) async {
            await Task {
                var output = Output()
                withUnsafeCurrentTask { $0?.cancel() }
                let total = Self.run(method, in: Self.network(), output: &output) {}
                #expect(total == 2)
                #expect(output.values.count == 5)
                #expect(output[SimpleEdge(source: 2, destination: 1)] == 0)
            }.value
        }
    }
#endif
