import Graphs
import Testing

struct OptimizationVerificationCancellationTests {
    private struct Key: Hashable {
        let id: Int
        var interrupts = false
        var onMatch: (() -> Void)?

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.id == rhs.id else { return false }
            lhs.onMatch?()
            rhs.onMatch?()
            return true
        }

        func hash(into hasher: inout Hasher) {
            if interrupts { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(id)
        }
    }

    // The loop violates the declared partition. Checking its destination interrupts the task.
    private struct Jobs: BipartiteGraph, VertexListGraph, IncidenceGraph {
        func leftPartition() -> [Key] { [Key(id: 0)] }
        func rightPartition() -> [Key] { [Key(id: 1)] }
        func vertices() -> [Key] { leftPartition() + rightPartition() }
        var vertexCount: Int { 2 }
        func partition(of vertex: Key) -> BipartitePartition? { vertex.id == 0 ? .left : .right }
        func outgoingEdges(of vertex: Key) -> [Int] { vertex.id == 0 ? [0] : [] }
        func source(of edge: Int) -> Key? { Key(id: 0) }
        func destination(of edge: Int) -> Key? { Key(id: 0, interrupts: true) }
    }

    @Test func interruptedPartitionLookup() async throws {
        try await Task {
            let jobs = Jobs()
            let result = try #require(MatchingResult(matchingEdges: [], in: jobs))
            let completed = try? jobs.withTaskCancellation { view in
                #expect(throws: CancellationError.self) { try result.verify(in: view) }
                return true
            }
            #expect(completed == nil)
            #expect(throws: VerificationError.invalidPartition) { try result.verify(in: jobs) }
        }.value
    }

    @Test func interruptedCutMembershipStopsBeforeTheNextVertex() async {
        await Task {
            let vertices = (0 ..< 32).map { Key(id: $0) }
            let edges: [SimpleEdge<Key>] = []
            let graph = InlineGraph(vertices: vertices, edges: edges)
            var compared: Set<Int> = []
            let members = vertices.dropFirst(2).map { vertex in
                Key(
                    id: vertex.id,
                    onMatch: {
                        compared.insert(vertex.id)
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                )
            }
            let flow = MaximumFlowResult<Key, SimpleEdge<Key>, Int>(
                flowValue: 0,
                edgeFlows: [:],
                residualCapacities: [:],
                cutEdges: [],
                sourceSideVertices: Set(members).union([vertices[0]]),
                sinkSideVertices: [vertices[1]]
            )
            let completed = try? graph.withTaskCancellation { view in
                #expect(throws: CancellationError.self) {
                    try flow.verify(in: view, from: vertices[0], to: vertices[1], capacity: .uniform(1))
                }
                return true
            }
            #expect(completed == nil)
            #expect(compared.count == 1)
        }.value
    }

    @Test func interruptedTerminalLookup() async {
        await Task {
            let source = Key(id: 0)
            let sink = Key(id: 1)
            let missing = Key(id: 2, interrupts: true)
            let graph = InlineGraph(edges: [(source, sink)])
            let edge = graph.edges()[0]
            let result = MaximumFlowResult(
                flowValue: 1,
                edgeFlows: [edge: 1],
                residualCapacities: [edge: 0],
                cutEdges: [edge],
                sourceSideVertices: [source],
                sinkSideVertices: [sink]
            )
            let completed = try? graph.withTaskCancellation { view in
                #expect(throws: CancellationError.self) {
                    try result.verify(in: view, from: source, to: missing, capacity: .uniform(1))
                }
                return true
            }
            #expect(completed == nil)
            #expect(throws: VerificationError.invalidTerminals) {
                try result.verify(in: graph, from: source, to: missing, capacity: .uniform(1))
            }
        }.value
    }
}
