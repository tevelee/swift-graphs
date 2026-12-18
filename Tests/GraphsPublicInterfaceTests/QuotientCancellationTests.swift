import Graphs
import Testing

struct QuotientCancellationTests {
    @Test(arguments: [true, false])
    func cancellingInitialValueStopsBeforeAccumulation(optIn: Bool) async {
        let calls = await Task {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)])
            let groups = VertexPartition(groups: [[0], [1], [2]])
            var calls: [String] = []
            func start() -> Int {
                calls.append("start")
                withUnsafeCurrentTask { $0?.cancel() }
                return 0
            }
            func run<G: IncidenceGraph & VertexListGraph>(_ input: G) where G.VertexDescriptor == Int {
                _ = input.quotient(by: groups, initialEdgeValue: start()) { count, _ in
                    calls.append("edge")
                    count += 1
                }
            }
            if optIn {
                do {
                    try graph.withTaskCancellation(run)
                    Issue.record("Expected cancellation")
                } catch is CancellationError {} catch { Issue.record(error) }
            } else {
                run(graph)
            }
            return calls
        }.value
        #expect(calls == (optIn ? ["start"] : ["start", "edge", "start", "edge", "start", "edge"]))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func cancellingAccumulatorStopsWithinBufferedRow() async {
            let calls = await Task {
                let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3), (1, 2), (2, 3), (3, 1)])
                let result = StronglyConnectedComponentsResult(components: [[0], [1, 2, 3]])
                var calls: [Int] = []
                do {
                    try graph.withTaskCancellation { input in
                        _ = result.condensation(in: input.memoized(), initialEdgeValue: 0) { count, edge in
                            calls.append(edge.destination)
                            count += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    }
                    Issue.record("Expected cancellation")
                } catch is CancellationError {} catch { Issue.record(error) }
                return calls
            }.value
            #expect(calls.count == 1)
        }
    #endif
}
