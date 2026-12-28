#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowInputCancellationTests {
        enum Stop: CaseIterable, Sendable {
            case before, vertices, vertex, edges, edge, source, destination, capacity
        }

        enum Method: CaseIterable, Sendable {
            case edmondsKarp, fordFulkerson, dinic, minimumCost
        }

        private final class Input: IncidenceGraph, EdgeListGraph, VertexListGraph {
            let stop: Stop
            init(_ stop: Stop) { self.stop = stop }
            var trace: [Stop] = []
            var vertexCount: Int { 2 }
            var edgeCount: Int { 1 }

            func read(_ point: Stop) {
                trace.append(point)
                if point == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }

            func vertices() -> AnyIterator<Int> {
                read(.vertices)
                var values = (0 ..< 2).makeIterator()
                return AnyIterator {
                    self.read(.vertex)
                    return values.next()
                }
            }

            func edges() -> AnyIterator<Int> {
                read(.edges)
                var values = (0 ..< 1).makeIterator()
                return AnyIterator {
                    self.read(.edge)
                    return values.next()
                }
            }

            func outgoingEdges(of v: Int) -> [Int] { v == 0 ? [0] : [] }
            func source(of edge: Int) -> Int? {
                read(.source)
                return 0
            }
            func destination(of edge: Int) -> Int? {
                read(.destination)
                return 1
            }
        }

        @Test(arguments: Method.allCases, Stop.allCases)
        func residualConstructionStopsAtTheCancellingRead(method: Method, stop: Stop) async {
            await Task {
                let input = Input(stop)
                let total = try? input.withTaskCancellation { graph in
                    input.read(.before)
                    let capacity = CostDefinition<CancellableGraphView<Input>, Int> { _, _ in
                        input.read(.capacity)
                        return 2
                    }
                    let value: Int
                    switch method {
                        case .edmondsKarp: value = graph.flow(from: 0, to: 1).maximum(using: .edmondsKarp(capacity: capacity)).flowValue
                        case .fordFulkerson: value = graph.flow(from: 0, to: 1).maximum(using: .fordFulkerson(capacity: capacity)).flowValue
                        case .dinic: value = graph.flow(from: 0, to: 1).maximum(using: .dinic(capacity: capacity)).flowValue
                        case .minimumCost:
                            let result = graph.flow(from: 0, to: 1).minimumCost(capacity: capacity, unitCost: .uniform(1))
                            #expect(!result.isFeasible)
                            value = result.flowValue
                    }
                    #expect(value == 0)
                    return value
                }
                #expect(total == nil)
                #expect(input.trace.last == stop)
            }.value
        }
    }
#endif
