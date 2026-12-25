#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowCancellationTests {
        enum Method: CaseIterable, Sendable {
            case breadthFirst, depthFirst, edmondsKarp, dinic, resultAdapter

            static var readingOutput: [Self] { allCases.filter { $0 != .resultAdapter } }
        }

        // Exercise the default map adapter that custom result-only strategies inherit.
        private struct ResultOnly<Base: MaximumFlowAlgorithm>: MaximumFlowAlgorithm {
            typealias Graph = Base.Graph
            typealias Flow = Base.Flow
            typealias Event = Base.Event
            let base: Base

            func maximumFlow(
                from source: Graph.VertexDescriptor,
                to sink: Graph.VertexDescriptor,
                in graph: Graph,
                observation: AlgorithmObservation<Event>?
            ) -> MaximumFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Flow> {
                base.maximumFlow(from: source, to: sink, in: graph, observation: observation)
            }
        }

        private struct Output: MutablePropertyMap {
            var values: [SimpleEdge<Int>: Int] = [:]
            var writes = 0
            var cancelOnWrite: Int?
            var cancelOnRead = false

            subscript(edge: SimpleEdge<Int>) -> Int {
                get {
                    if cancelOnRead { withUnsafeCurrentTask { $0?.cancel() } }
                    return values[edge] ?? -1
                }
                set {
                    writes += 1
                    values[edge] = newValue
                    if writes == cancelOnWrite { withUnsafeCurrentTask { $0?.cancel() } }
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
            func solve<A: MaximumFlowAlgorithm<G, Int>>(_ algorithm: A) -> Int {
                graph.maximumFlow(from: 0, to: 3, storingEdgeFlowsIn: &output, using: algorithm.observing { _ in step() })
            }
            switch method {
                case .breadthFirst: return solve(.fordFulkerson(capacity: capacity))
                case .depthFirst: return solve(FordFulkerson(capacity: capacity).augmentingPaths(using: .dfs()))
                case .edmondsKarp: return solve(.edmondsKarp(capacity: capacity))
                case .dinic: return solve(.dinic(capacity: capacity))
                case .resultAdapter: return solve(ResultOnly(base: EdmondsKarp(capacity: capacity)))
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
                        let value = Self.run(method, in: graph, output: &output) {
                            seen += 1
                            if seen == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        #expect(value == 0, "cancelled at event \(stop + 1)")
                        return value
                    }
                    #expect(result == nil)
                    #expect(seen == stop + 1, "cancelled at event \(stop + 1)")
                    #expect(output.writes == 0, "cancelled at event \(stop + 1)")
                }.value
            }
        }

        @Test(arguments: Method.allCases)
        func outputCancellationStopsAtTheCancellingWrite(_ method: Method) async {
            var control = Output()
            _ = Self.run(method, in: Self.network(), output: &control) {}
            #expect(control.writes > 0)
            for stop in 0 ..< control.writes {
                await Task {
                    var output = Output(cancelOnWrite: stop + 1)
                    let result = try? Self.network().withTaskCancellation { graph in
                        let value = Self.run(method, in: graph, output: &output) {}
                        #expect(value == 0, "cancelled at write \(stop + 1)")
                        return value
                    }
                    #expect(result == nil)
                    #expect(output.writes == stop + 1)
                }.value
            }
        }

        @Test(arguments: Method.readingOutput)
        func cancellingWhileReadingTheMapPreventsTheFollowingWrite(_ method: Method) async {
            await Task {
                var output = Output(cancelOnRead: true)
                let result = try? Self.network().withTaskCancellation { graph in
                    let value = Self.run(method, in: graph, output: &output) {}
                    #expect(value == 0)
                    return value
                }
                #expect(result == nil)
                #expect(output.writes == 5)
                #expect(output.values.values.allSatisfy { $0 == 0 })
            }.value
        }

        private static func minimumCost<G: IncidenceGraph<Int, SimpleEdge<Int>> & VertexListGraph & EdgeListGraph>(
            in graph: G,
            demand: Int?,
            step: @escaping () -> Void
        ) -> MinimumCostFlowResult<Int, SimpleEdge<Int>, Int> {
            let one = CostDefinition<G, Int>.edge { _ in
                step()
                return 1
            }
            return graph.minimumCostFlow(
                from: 0,
                to: 3,
                demand: demand,
                using: .successiveShortestPaths(capacity: one, unitCost: one).observing { _ in step() }
            )
        }

        // Include both successful and unsatisfied demands. Finishing with too little
        // capacity still gives a valid assignment, unlike a half-applied augmentation.
        @Test(arguments: [nil, 0, 1, 2, 3] as [Int?])
        func interruptedMinimumCostFlowDiscardsTheAssignment(demand: Int?) async {
            var count = 0
            let complete = Self.minimumCost(in: Self.network(), demand: demand) { count += 1 }
            let expected = min(demand ?? 2, 2)
            #expect(complete.flowValue == expected && complete.totalCost == 2 * expected)
            #expect(complete.isFeasible == (demand != 3))
            #expect(complete.edgeFlows.count == 5 && count > 0)

            for stop in 0 ..< count {
                await Task {
                    var seen = 0
                    let result = try? Self.network().withTaskCancellation { graph in
                        let flow = Self.minimumCost(in: graph, demand: demand) {
                            seen += 1
                            if seen == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        #expect(flow.edgeFlows.isEmpty && flow.flowValue == 0 && flow.totalCost == 0, "cancelled at callback \(stop + 1)")
                        #expect(!flow.isFeasible)
                        return flow.flowValue
                    }
                    #expect(result == nil && seen == stop + 1)
                }.value
            }
        }

        @Test func minimumCostFlowRequiresOptInForCancellation() async {
            await Task {
                let graph = Self.network()
                _ = try? graph.withTaskCancellation { view in
                    withUnsafeCurrentTask { $0?.cancel() }
                    let interrupted = view.minimumCostFlow(from: 0, to: 0, capacity: .uniform(1), unitCost: .uniform(1))
                    #expect(!interrupted.isFeasible && interrupted.edgeFlows.isEmpty)
                }
                let complete = Self.minimumCost(in: graph, demand: nil) {}
                #expect(complete.isFeasible && complete.flowValue == 2 && complete.totalCost == 4)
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
