import Graphs
import Testing

struct UndirectedRowTransferTests {
    private final class LocalNetwork: BidirectionalGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        enum Stage: Sendable { case provider, iterator }
        struct Row: Sequence {
            let stage: Stage

            func makeIterator() -> IndexingIterator<[Int]> {
                if stage == .iterator { withUnsafeCurrentTask { $0?.cancel() } }
                return [1].makeIterator()
            }
        }

        let stage: Stage
        var opened: [Int] = []

        init(_ stage: Stage) { self.stage = stage }

        func outgoingEdges(of vertex: Int) -> Row {
            opened.append(1)
            if stage == .provider { withUnsafeCurrentTask { $0?.cancel() } }
            return Row(stage: stage)
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            opened.append(2)
            return [2]
        }

        func edges() -> [Int] { [1, 2] }
        var edgeCount: Int { 2 }
        func inDegree(of vertex: Int) -> Int { 1 }
        func outDegree(of vertex: Int) -> Int { 1 }
        func source(of edge: Int) -> Int? { edge == 1 ? 0 : 1 }
        func destination(of edge: Int) -> Int? { edge == 1 ? 1 : 0 }
    }

    @MainActor
    @Test(arguments: [false, true], [false, true])
    func cancellingWhileOpeningTheFirstHalfExhaustsBothHalves(incoming: Bool, inProvider: Bool) async throws {
        let local = LocalNetwork(inProvider ? .provider : .iterator)
        let view = try local.withTaskCancellation { $0.undirected() }
        let row = incoming ? view.incomingEdges(of: 0) : view.outgoingEdges(of: 0)
        var saved: UndirectedGraphView<CancellableGraphView<LocalNetwork>>.OutgoingEdges.Iterator?
        await Task { @MainActor in
            saved = row.makeIterator()
            #expect(Task.isCancelled)
        }.value
        var iterator = try #require(saved)
        #expect(!Task.isCancelled)
        #expect(iterator.next() == nil)
        #expect(iterator.next() == nil)
        #expect(local.opened == [1])
    }

    @Test func aStandaloneListingCanLeaveItsLocalGraph() async {
        let edges = LocalNetwork(.provider).undirected().edges()
        let worker = Task.detached { edges.map(\.base) }
        var iterator = edges.makeIterator()
        #expect(iterator.next()?.base == 1)
        let tail = await Task.detached { [iterator] in Array(IteratorSequence(iterator)).map(\.base) }.value
        #expect(tail == [2])
        #expect(await worker.value == [1, 2])
    }

    @Test func aRowAndItsCursorKeepBothOrientationsAcrossTasks() async {
        let graph = InlineGraph(edges: [(0, 1), (2, 0), (0, 0), (0, 1)]).indexingIncomingEdges().undirected()
        for row in [graph.outgoingEdges(of: 0), graph.incomingEdges(of: 0)] {
            let expected = Array(row)
            #expect(expected.count == 5)
            let worker = Task.detached { Array(row) }
            var cursor = row.makeIterator()
            for offset in 0 ... expected.count {
                let rest = await Task.detached { [cursor] in Array(IteratorSequence(cursor)) }.value
                #expect(rest == Array(expected.dropFirst(offset)))
                _ = cursor.next()
            }
            #expect(await worker.value == expected)
        }
    }
}
