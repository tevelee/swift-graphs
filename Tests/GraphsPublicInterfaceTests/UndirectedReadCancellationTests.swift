import Graphs
import Testing

struct UndirectedReadCancellationTests {
    @MainActor
    @Test(arguments: [false, true], [0, 1])
    func cancellingAFilterStopsBothOrientations(memoized: Bool, start: Int) async throws {
        var visited: [Int] = []
        var interrupt = false
        let graph = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges().filterVertices { vertex in
            visited.append(vertex)
            if interrupt && vertex == 0 { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }.undirected()
        let edge = try #require(Array(graph.outgoingEdges(of: start)).first)
        let checked = try graph.withTaskCancellation { $0 }
        let cached = try graph.memoized().withTaskCancellation { $0 }
        func read() -> Int? {
            memoized ? cached.source(of: edge) : checked.source(of: edge)
        }

        visited = []
        interrupt = true
        await Task { @MainActor in
            #expect(read() == nil)
            #expect(Task.isCancelled)
            #expect(visited == [0])
        }.value
        interrupt = false
        visited = []
        #expect(read() == start)
        #expect(visited == [0, 1])
    }

    @Test func enteringTheClosureDoesNotRecheckPairs() throws {
        var reads = 0
        let graph = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges().undirected().filterEdges { _ in
            reads += 1
            return true
        }.undirected()
        let initialReads = reads
        try graph.withTaskCancellation { _ in
            #expect(reads == initialReads)
        }
    }

    private final class Roads: BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var openedIncoming = false

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            AnyIterator {
                withUnsafeCurrentTask { $0?.cancel() }
                return nil
            }
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            openedIncoming = true
            return [0]
        }

        func outDegree(of vertex: Int) -> Int {
            withUnsafeCurrentTask { $0?.cancel() }
            return 0
        }

        func inDegree(of vertex: Int) -> Int {
            openedIncoming = true
            return 1
        }

        func source(of edge: Int) -> Int? { 1 }
        func destination(of edge: Int) -> Int? { 0 }
    }

    @Test(arguments: [false, true], [false, true])
    func cancellingTheFirstHalfKeepsTheSecondClosed(incoming: Bool, count: Bool) async {
        await Task {
            let roads = Roads()
            let result = try? roads.undirected().withTaskCancellation { graph in
                if count {
                    let total = incoming ? graph.inDegree(of: 0) : graph.outDegree(of: 0)
                    #expect(total == 0)
                } else {
                    let row = incoming ? graph.incomingEdges(of: 0) : graph.outgoingEdges(of: 0)
                    #expect(Array(row).isEmpty)
                }
                return true
            }
            #expect(result == nil)
            #expect(!roads.openedIncoming)
        }.value
    }

    @Test func aSecondSelectionKeepsTheCancellationCheckInsideTheFirstRow() async {
        await Task {
            let roads = Roads()
            let filtered = roads.undirected().filterEdges { _ in true }
            let result = try? filtered.withTaskCancellation { graph in
                let visible = graph.filterVertices { _ in true }
                #expect(!visible.isIsolated(vertex: 0))
                return true
            }
            #expect(result == nil)
            #expect(!roads.openedIncoming)
        }.value
    }
}
