import Graphs
import Testing

struct BoundTiedPathTests {
    @Test func oneSearchSupportsOneRouteAllTiesAndCounts() {
        let graph = InlineGraph(vertices: 0 ... 4, edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
        let routes = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        #expect(routes.source == 0 && routes.isComplete)
        #expect(routes.hasPath(to: 3))
        #expect(routes.distance(to: 3) == .finite(2))
        #expect(routes.path(to: 3)?.vertices == routes.unbound.path(to: 3, in: graph)?.vertices)
        #expect(routes.allPaths(to: 3).map(\.vertices) == Array(routes.paths(to: 3)).map(\.vertices))
        #expect(routes.pathCount(to: 3) == 2)
        #expect(routes.pathCount(to: 0) == 1)
        #expect(routes.pathCount(to: 4) == 0)
        #expect(routes.pathCount(to: 5) == nil)
        let partial = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(1).recordingAllPredecessors())
        #expect(!partial.isComplete && !partial.hasPath(to: 0))
        #expect(partial.pathCount(to: 0) == nil)
        #expect(partial.allPaths(to: 3).isEmpty)
        #expect(partial.closestVertex { _ in true } == nil)
        #expect(partial.shortestDistance { _ in true } == nil)
        #expect(partial.shortestPath { _ in true } == nil)
        #expect(partial.predecessorSubgraph(to: 3) == nil)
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
        let routes = BoundPathsWithAllPredecessors(
            graph: graph,
            saved: ShortestPathsWithAllPredecessors<Int, Int, Int>(
                source: 0,
                distances: [0: .finite(0), 1: .finite(1)],
                predecessors: [1: Array(1 ... 256)]
            )
        )
        let trips = routes.paths(to: 1)
        #expect(graph.reads == 0)
        #expect(trips.prefix(1).first(where: { _ in true })?.edges == [1])
        #expect(graph.reads == 1)
        #expect(routes.pathCount(to: 1, as: UInt8.self) == nil)
        #expect(routes.pathCount(to: 1) == 256)
        let broken = BoundPathsWithAllPredecessors(
            graph: graph,
            saved: ShortestPathsWithAllPredecessors<Int, Int, Int>(
                source: 0,
                distances: [0: .finite(0), 1: .finite(1)],
                predecessors: [1: [0]]
            )
        )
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
            let routes = BoundPathsWithAllPredecessors(graph: view, saved: saved)
            let iterator = routes.paths(to: 1).makeIterator()
            #expect(iterator.next()?.edges == [1])
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(iterator.next() == nil)
            #expect(routes.pathCount(to: 1) == nil)
            #expect(routes.distance(to: 1) == nil)
            #expect(graph.reads == 1)
        }.value
    }

    @Test func selectTheClosestStopBeforeInspectingItsAlternatives() throws {
        let graph = InlineGraph(vertices: 0 ... 5, edges: [(0, 1), (0, 2), (1, 3), (2, 3), (2, 4)])
        let trips = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let stops: Set<Int> = [3, 5]
        let stop = try #require(trips.closestVertex(where: stops.contains))
        #expect(stop == 3)
        #expect(trips.shortestDistance(where: stops.contains) == 2)
        #expect(trips.shortestPath(where: stops.contains)?.edges == trips.path(to: stop)?.edges)
        #expect(trips.pathCount(to: stop) == 2)
        let selected = try #require(trips.predecessorSubgraph(to: stop))
        #expect(Set(selected.vertices()) == [0, 1, 2, 3])
        #expect(selected.edgeCount == 4)
        #expect(trips.predecessorSubgraph(to: 5) == nil)
        #expect(trips.closestVertex { $0 == 5 } == nil)
        #expect(trips.shortestDistance { $0 == 5 } == nil)
        #expect(trips.shortestPath { $0 == 5 } == nil)
    }

    @Test func interruptedGoalSelectionDoesNotReadPredecessors() async throws {
        try await Task {
            let graph = Roads()
            let view = try graph.withTaskCancellation { $0 }
            let saved = ShortestPathsWithAllPredecessors<Int, Int, Int>(
                source: 0,
                distances: [0: .finite(0), 1: .finite(1)],
                predecessors: [1: [1, 2]]
            )
            let routes = BoundPathsWithAllPredecessors(graph: view, saved: saved)
            #expect(routes.closestVertex { $0 != 0 } == 1)
            #expect(routes.shortestDistance { $0 != 0 } == 1)
            var calls = 0
            let stop: (Int) -> Bool = { _ in
                calls += 1
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            #expect(routes.closestVertex(where: stop) == nil)
            #expect(routes.shortestDistance(where: stop) == nil)
            #expect(routes.shortestPath(where: stop) == nil)
            #expect(routes.predecessorSubgraph(to: 1) == nil)
            #expect(calls == 1)
            #expect(graph.reads == 0)
        }.value
    }
}
