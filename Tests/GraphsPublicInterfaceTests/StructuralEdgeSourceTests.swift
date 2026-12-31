import Graphs
import Testing

struct StructuralEdgeSourceTests {
    private final class Rows: IncidenceGraph, VertexListGraph {
        let start: Int?
        let end: Int
        var interrupt = false
        var reads: [String] = []

        init(from start: Int?, to end: Int) {
            self.start = start
            self.end = end
        }

        func vertices() -> [Int] { [0, 1] }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [7] : [] }

        func source(of edge: Int) -> Int? {
            reads.append("source")
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return start
        }

        func destination(of edge: Int) -> Int? {
            reads.append("destination")
            return end
        }
    }

    @Test(arguments: [nil, 1] as [Int?])
    func aRowCannotTurnALoopIntoAForwardEdge(start: Int?) {
        let graph = Rows(from: start, to: 1)
        #expect(throws: VerificationError.invalidOrder) {
            try TopologicalSortResult(sortedVertices: [0, 1]).verify(in: graph)
        }
        #expect(throws: VerificationError.invalidPartition) {
            try graph.verify(bipartition: (left: [0], right: [1]))
        }
        #expect(graph.reads == ["source", "source"])
    }

    @Test(arguments: [nil, 1] as [Int?])
    func aRowCannotTurnAnIncomingEdgeIntoALoop(start: Int?) {
        let graph = Rows(from: start, to: 0)
        let cycle = TopologicalSortResult<Int>(sortedVertices: [], hasCycle: true, cycleVertices: [0])
        #expect(throws: VerificationError.invalidCycle) { try cycle.verify(in: graph) }
        #expect(throws: VerificationError.invalidCycle) { try graph.verify(oddCycle: [0]) }
        #expect(graph.reads == ["source", "source"])
    }

    @Test func cancellationInTheSourceLookupStopsBeforeTheDestination() async {
        await Task {
            let input = Rows(from: 0, to: 1)
            input.interrupt = true
            let order = TopologicalSortResult(sortedVertices: [0, 1])
            _ = try? input.withTaskCancellation { graph in
                #expect(throws: CancellationError.self) { try order.verify(in: graph) }
            }
            #expect(input.reads == ["source"])
            #expect(Task.isCancelled)
            #expect(throws: Never.self) { try order.verify(in: input) }
            #expect(input.reads == ["source", "source", "destination"])
        }.value
    }
}
