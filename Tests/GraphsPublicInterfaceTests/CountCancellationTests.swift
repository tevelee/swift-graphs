import Graphs
import Testing

struct CountCancellationTests {
    private final class Loop: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        let stop: Int
        var reads: [String] = []

        init(stop: Int) { self.stop = stop }

        func read(_ operation: String) -> Int {
            reads.append(operation)
            if reads.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
            return 1
        }

        func vertices() -> [Int] { [0] }
        func edges() -> [Int] { [0] }
        func outgoingEdges(of vertex: Int) -> [Int] { [0] }
        func incomingEdges(of vertex: Int) -> [Int] { [0] }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 0 }
        var vertexCount: Int { read("vertices") }
        var edgeCount: Int { read("edges") }
        func outDegree(of vertex: Int) -> Int { read("out") }
        func inDegree(of vertex: Int) -> Int { read("in") }
    }

    @Test(arguments: 1 ... 5)
    func countsDiscardTheCancellingReadAndSkipLaterGetters(stop: Int) async {
        await Task {
            let input = Loop(stop: stop)
            let result = try? input.withTaskCancellation { view in
                _ = input.read("before")
                let counts = [view.vertexCount, view.edgeCount, view.inDegree(of: 0), view.outDegree(of: 0)]
                #expect(counts == (2 ... 5).map { $0 < stop ? 1 : 0 })
                return counts
            }
            #expect(result == nil)
            #expect(input.reads == Array(["before", "vertices", "edges", "in", "out"].prefix(stop)))
        }.value
    }

    @Test(arguments: 1 ... 3, [false, true])
    func totalDegreeDiscardsBothPartsAfterCancellation(stop: Int, reversed: Bool) async {
        await Task {
            let input = Loop(stop: stop)
            let result = try? input.withTaskCancellation { view in
                _ = input.read("before")
                let count = reversed ? view.reversed().degree(of: 0) : view.degree(of: 0)
                #expect(count == 0)
                return count
            }
            #expect(result == nil)
            let reads = reversed ? ["before", "out", "in"] : ["before", "in", "out"]
            #expect(input.reads == Array(reads.prefix(stop)))
        }.value
    }
}
