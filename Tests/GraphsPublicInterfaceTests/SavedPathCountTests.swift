import Graphs
import Testing

struct SavedPathCountTests {
    @Test func aMissingLabelDiffersFromAnUnreachableVertex() {
        let graph = InlineGraph(vertices: [0, 1, 2], edges: [(0, 1)])
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        #expect(saved.pathCount(to: 0, in: graph) == 1)
        #expect(saved.pathCount(to: 1, in: graph) == 1)
        #expect(saved.pathCount(to: 2, in: graph) == 0)
        #expect(saved.pathCount(to: 3, in: graph) == nil)
        let interrupted = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(1).recordingAllPredecessors())
        #expect(interrupted.pathCount(to: 0, in: graph) == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func zeroCostTiesKeepTheCurrentBranchOutOfTheCount() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 1)
                (0, 2, 1)
                (1, 2, 0)
                (2, 1, 0)
                (2, 2, 0)
                (1, 3, 1)
                (2, 3, 1)
                (2, 3, 1)
                (0, 3, 5)
            }
            let saved = graph.shortestPaths(from: 0, using: .dijkstra(weight: .value).recordingAllPredecessors())
            #expect(graph.shortestPathCount(from: 0, to: 3) == 1)
            #expect(saved.pathCount(to: 3, in: graph) == 6)
            for vertex in 0 ... 3 {
                #expect(saved.pathCount(to: vertex, in: graph) == saved.allPaths(to: vertex, in: graph).count)
            }
        }
    #endif

    // Count endpoint reads independently of the number of paths. These
    // descriptors have no equality requirement and the graph cannot replay rows.
    private struct Step {
        let start: Int
        let end: Int
    }

    private final class Line: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Step
        var reads = 0
        var interruptAt: Int?
        func outgoingEdges(of vertex: Int) -> [Step] {
            Issue.record("Counting saved paths must not start another search")
            return []
        }
        func source(of edge: Step) -> Int? {
            reads += 1
            if reads == interruptAt { withUnsafeCurrentTask { $0?.cancel() } }
            return edge.start
        }
        func destination(of edge: Step) -> Int? { edge.end }
    }

    private func doubledLine(_ length: Int) -> ShortestPathsWithAllPredecessors<Int, Step, Int> {
        var labels: [Int: Cost<Int>] = [0: .finite(0)]
        var incoming: [Int: [Step]] = [:]
        for vertex in 1 ... length {
            labels[vertex] = .finite(vertex)
            incoming[vertex] = Array(repeating: Step(start: vertex - 1, end: vertex), count: 2)
        }
        return .init(source: 0, distances: labels, predecessors: incoming)
    }

    @Test func parallelTiesSharePrefixesAndCheckOverflow() {
        let graph = Line()
        let saved = doubledLine(64)
        #expect(saved.pathCount(to: 40, in: graph, as: UInt64.self) == 1 << 40)
        #expect(graph.reads == 80)
        #expect(saved.pathCount(to: 7, in: graph, as: UInt8.self) == 128)
        #expect(saved.pathCount(to: 8, in: graph, as: UInt8.self) == nil)
        #expect(saved.pathCount(to: 63, in: graph) == nil)
        #expect(saved.pathCount(to: 64, in: graph, as: Double.self) == 18_446_744_073_709_551_616)
    }

    @Test func aBrokenPredecessorCannotCertifyACount() {
        let graph = Line()
        let saved = ShortestPathsWithAllPredecessors<Int, Step, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1)],
            predecessors: [1: [Step(start: 0, end: 1), Step(start: 0, end: 2)]]
        )
        #expect(saved.pathCount(to: 1, in: graph) == nil)
    }

    @Test func sharingACyclicSuffixDoesNotMultiplyWorkInsideAnEarlierCycle() {
        // Two ways into each side of the zero-cost cycle, then 20 doubled steps.
        let graph = Line()
        var incoming: [Int: [Step]] = [
            1: [Step(start: 0, end: 1), Step(start: 2, end: 1)],
            2: [Step(start: 0, end: 2), Step(start: 1, end: 2)],
            3: [Step(start: 1, end: 3), Step(start: 2, end: 3)],
        ]
        for v in 4 ... 23 { incoming[v] = Array(repeating: Step(start: v - 1, end: v), count: 2) }
        let labels = Dictionary(uniqueKeysWithValues: (0 ... 23).map { ($0, Cost<Int>.finite(0)) })
        let saved = ShortestPathsWithAllPredecessors(source: 0, distances: labels, predecessors: incoming)
        #expect(saved.pathCount(to: 23, in: graph) == 4 << 20)
        #expect(graph.reads == 50)
    }

    @Test(arguments: [1, 8, 16])
    func cancellingAnEndpointDiscardsTheCount(_ stop: Int) async throws {
        try await Task {
            let graph = Line()
            let view = try graph.withTaskCancellation { $0 }
            let saved = doubledLine(8)
            graph.interruptAt = stop
            #expect(saved.pathCount(to: 8, in: view) == nil)
            #expect(graph.reads == stop)
            #expect(saved.pathCount(to: 8, in: graph) == 256)
        }.value
    }
}
