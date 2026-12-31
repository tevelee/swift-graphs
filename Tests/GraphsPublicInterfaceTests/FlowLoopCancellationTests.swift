import Graphs
import Testing

struct FlowLoopCancellationTests {
    enum Stop: Sendable, CaseIterable { case comparingLoop, readingIdentity }

    private struct Vertex: Hashable {
        let id: Int
        var onMatch: (() -> Void)?

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.id == rhs.id else { return false }
            lhs.onMatch?()
            rhs.onMatch?()
            return true
        }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    private struct Identity: Hashable {
        let network: Network
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.network === rhs.network }

        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { network.lateHashes += 1 }
            hasher.combine(ObjectIdentifier(network))
        }
    }

    // One loop at an isolated pump. Both incidences share the cached endpoints.
    private final class Network: UndirectedIncidenceGraph, VertexListGraph {
        let stop: Stop
        var identities = 0
        var lateHashes = 0

        init(_ stop: Stop) { self.stop = stop }
        func vertices() -> [Vertex] { [Vertex(id: 0), Vertex(id: 1), Vertex(id: 2)] }
        func outgoingEdges(of vertex: Vertex) -> [Int] { vertex.id == 2 ? [0, 0] : [] }
        func source(of edge: Int) -> Vertex? { Vertex(id: 2) }

        func destination(of edge: Int) -> Vertex? {
            Vertex(id: 2) {
                if self.stop == .comparingLoop && self.identities == 1 {
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            }
        }

        func edgeIdentity(of edge: Int) -> Identity {
            identities += 1
            if stop == .readingIdentity { withUnsafeCurrentTask { $0?.cancel() } }
            return Identity(network: self)
        }
    }

    @Test(arguments: Stop.allCases)
    func stopBeforeUsingInterruptedIdentity(_ stop: Stop) async throws {
        try await Task {
            let graph = Network(stop)
            let s = Vertex(id: 0)
            let t = Vertex(id: 1)
            let flow = MaximumFlowResult(
                flowValue: 0,
                edgeFlows: [0: 0],
                residualCapacities: [0: 3],
                cutEdges: [],
                sourceSideVertices: [s, Vertex(id: 2)],
                sinkSideVertices: [t]
            )

            let view = try graph.withTaskCancellation { $0 }
            #expect(throws: CancellationError.self) {
                try flow.verify(in: view, from: s, to: t, capacity: .uniform(3))
            }
            #expect(graph.identities == 1)
            #expect(graph.lateHashes == 0)

            // Plain graphs still pair both incidences in a cancelled task.
            graph.identities = 0
            try flow.verify(in: graph, from: s, to: t, capacity: .uniform(3))
            #expect(graph.identities == 2)
        }.value
    }
}
