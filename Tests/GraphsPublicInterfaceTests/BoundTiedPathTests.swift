import Graphs
import Testing

struct BoundTiedPathTests {
    @Test func oneBindingSupportsOneRouteAllTiesAndCounts() {
        let graph = InlineGraph(vertices: 0 ... 4, edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let routes = saved.bound(to: graph)
        #expect(routes.source == 0 && routes.isComplete)
        #expect(routes.hasPath(to: 3))
        #expect(routes.distance(to: 3) == .finite(2))
        #expect(routes.path(to: 3)?.vertices == saved.path(to: 3, in: graph)?.vertices)
        #expect(routes.allPaths(to: 3).map(\.vertices) == Array(routes.paths(to: 3)).map(\.vertices))
        #expect(routes.pathCount(to: 3) == 2)
        #expect(routes.pathCount(to: 0) == 1)
        #expect(routes.pathCount(to: 4) == 0)
        #expect(routes.pathCount(to: 5) == nil)
        let partial = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(1).recordingAllPredecessors()).bound(to: graph)
        #expect(!partial.isComplete && !partial.hasPath(to: 0))
        #expect(partial.pathCount(to: 0) == nil)
        #expect(partial.allPaths(to: 3).isEmpty)
    }

    private final class Roads: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var reads = 0

        func outgoingEdges(of vertex: Int) -> [Int] {
            Issue.record("A saved route must not start another search")
            return []
        }
        func source(of edge: Int) -> Int? {
            reads += 1
            return edge == 0 ? nil : 0
        }
        func destination(of edge: Int) -> Int? { 1 }
    }

    @Test func bindingAndTakingAPrefixLeaveOtherEdgesUntouched() {
        let graph = Roads()
        let routes = ShortestPathsWithAllPredecessors<Int, Int, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1)],
            predecessors: [1: Array(1 ... 256)]
        ).bound(to: graph)
        let trips = routes.paths(to: 1)
        #expect(graph.reads == 0)
        #expect(trips.prefix(1).first(where: { _ in true })?.edges == [1])
        #expect(graph.reads == 1)
        #expect(routes.pathCount(to: 1, as: UInt8.self) == nil)
        #expect(routes.pathCount(to: 1) == 256)
        let broken = ShortestPathsWithAllPredecessors<Int, Int, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1)],
            predecessors: [1: [0]]
        ).bound(to: graph)
        #expect(broken.path(to: 1) == nil)
        #expect(broken.pathCount(to: 1) == nil)
    }

    @Test func cancellationBetweenRoutesStopsTheIterator() async throws {
        try await Task {
            let graph = Roads()
            let view = try graph.withTaskCancellation { $0 }
            let saved = ShortestPathsWithAllPredecessors<Int, Int, Int>(
                source: 0,
                distances: [0: .finite(0), 1: .finite(1)],
                predecessors: [1: [1, 2]]
            )
            let routes = saved.bound(to: view)
            let iterator = routes.paths(to: 1).makeIterator()
            #expect(iterator.next()?.edges == [1])
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(iterator.next() == nil)
            #expect(routes.pathCount(to: 1) == nil)
            #expect(routes.distance(to: 1) == nil)
            #expect(graph.reads == 1)
        }.value
    }
}
