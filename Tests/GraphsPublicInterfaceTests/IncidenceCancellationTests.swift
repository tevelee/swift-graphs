import Graphs
import Testing

struct IncidenceCancellationTests {
    private final class Probe: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>

        var lists = 0
        var rows: [Int] = []
        var reads = 0
        var cancelAt = 3
        var cancelInIterator = false

        func vertices() -> ClosedRange<Int> {
            lists += 1
            return 0 ... 32
        }

        func outgoingEdges(of vertex: Int) -> some Sequence<EdgeDescriptor> {
            rows.append(vertex)
            return (1 ... 32).lazy.map { target in
                if self.cancelInIterator && target == self.cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
                return EdgeDescriptor(source: vertex, destination: target)
            }
        }

        func outDegree(of vertex: Int) -> Int { 32 }
        func source(of edge: EdgeDescriptor) -> Int? { read(edge.source) }
        func destination(of edge: EdgeDescriptor) -> Int? { read(edge.destination) }

        private func read(_ vertex: Int) -> Int? {
            reads += 1
            if !cancelInIterator && reads == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
            return vertex
        }
    }

    enum Index: CaseIterable, Sendable {
        case incoming, weak, snapshot

        fileprivate func build<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> Int
        where G.VertexDescriptor == Int, G.EdgeDescriptor: Hashable {
            switch self {
                case .incoming: graph.indexingIncomingEdges().inDegree(of: 1)
                case .weak: graph.weakNeighborIndex().count
                case .snapshot: graph.snapshot().edgeCount
            }
        }
    }

    @Test(arguments: Index.allCases, [0, 3])
    func bufferedRowsStopAtTheCancellingEndpoint(_ index: Index, limit: Int) async {
        await Task {
            let graph = Probe()
            graph.cancelAt = limit
            let answer: Int? = try? graph.withTaskCancellation { view in
                if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                let count = index.build(view.memoized())
                #expect(count == 0)
                return count
            }
            #expect(answer == nil)
            #expect(graph.lists == (limit == 0 ? 0 : 1))
            #expect(graph.rows == (limit == 0 ? [] : [0]))
            #expect(graph.reads == limit)
        }.value
    }

    @Test(arguments: Index.allCases)
    func anEdgeThatCancelsFromNextIsNeverResolved(_ index: Index) async {
        await Task {
            let graph = Probe()
            graph.cancelInIterator = true
            let answer = try? graph.withTaskCancellation { index.build($0) }
            #expect(answer == nil)
            #expect(graph.rows == [0])
            #expect(graph.reads == 2)
        }.value
    }

    @Test(arguments: Index.allCases)
    func ordinaryIndexesFinishInCancelledTasks(_ index: Index) async {
        await Task {
            let graph = Probe()
            withUnsafeCurrentTask { $0?.cancel() }
            let count = index.build(graph.memoized())
            #expect(count == (index == .snapshot ? 33 * 32 : 33))
            #expect(graph.rows == Array(0 ... 32))
            #expect(graph.reads == 33 * 32)
        }.value
    }
}
