import Graphs
import Testing

struct QuotientCancellationTests {
    private final class Vertex: Hashable {
        var onHash: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash?()
        }
    }

    private final class Input: IncidenceGraph, VertexListGraph {
        let start = Vertex()
        let end = Vertex()
        var rows = 0
        var onDestination: (() -> Void)?

        var vertexCount: Int { 2 }
        func vertices() -> [Vertex] { [start, end] }
        func outgoingEdges(of vertex: Vertex) -> [Int] {
            rows += 1
            return vertex === start ? [0] : []
        }

        func source(of edge: Int) -> Vertex? { start }
        func destination(of edge: Int) -> Vertex? {
            onDestination?()
            return end
        }
    }

    enum EndpointRead: CaseIterable {
        case sourceHash, destination, destinationHash
    }

    @Test(arguments: EndpointRead.allCases)
    func cancellingEndpointStopsBeforeNextRead(during read: EndpointRead) async throws {
        try await Task {
            let graph = Input()
            let groups = VertexPartition(groups: [[graph.start], [graph.end]])
            let view = try graph.withTaskCancellation { $0 }
            var lateHashes = 0
            graph.end.onHash = {
                if Task.isCancelled { lateHashes += 1 }
            }
            let cancel: () -> Void = { withUnsafeCurrentTask { $0?.cancel() } }
            switch read {
                case .sourceHash: graph.start.onHash = cancel
                case .destination: graph.onDestination = cancel
                case .destinationHash: graph.end.onHash = cancel
            }
            var calls = 0
            func initialValue() -> Int {
                calls += 1
                return 0
            }
            let result = view.quotient(by: groups, initialEdgeValue: initialValue()) { count, _ in
                calls += 1
                count += 1
            }
            #expect(Task.isCancelled)
            #expect(result.vertexCount == 0 && result.edgeCount == 0)
            #expect(graph.rows == (read == .sourceHash ? 0 : 1))
            #expect(lateHashes == 0)
            #expect(calls == 0)
        }.value
    }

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
