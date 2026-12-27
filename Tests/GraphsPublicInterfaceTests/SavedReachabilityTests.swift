import Graphs
import Testing

struct SavedReachabilityTests {
    @Test func filterBySavedDistance() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (4, 4)])
        let row = graph.shortestPaths(from: 0)
        let tied = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let candidates = [3, 5, 0, 4, 1]
        #expect(candidates.filter(row.hasPath(to:)) == [3, 0, 1])
        #expect(candidates.filter(row.bound(to: graph).hasPath(to:)) == [3, 0, 1])
        #expect(candidates.filter(tied.hasPath(to:)) == [3, 0, 1])
    }

    @Test func incompleteSearchesReportOnlySavedFiniteDistances() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().stoppingAfterExpanding(1)
        let row = graph.shortestPaths(from: 0, using: bfs)
        let tied = graph.shortestPaths(from: 0, using: bfs.recordingAllPredecessors())
        #expect(!row.isComplete && !tied.isComplete)
        #expect(row.hasPath(to: 0))
        #expect(!row.bound(to: graph).hasPath(to: 2))
        #expect(!tied.hasPath(to: 0))
    }

    @Test func onlyValidLabelsCountEvenWithoutASavedSource() {
        let graph = InlineGraph(edges: [(0, 1)])
        for invalid in [false, true] {
            let row = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
                distances: [1: .finite(1)],
                predecessors: [:],
                hasNegativeCycle: invalid
            )
            #expect(row.hasPath(to: 1) == !invalid)
            #expect(row.bound(to: graph).hasPath(to: 1) == !invalid)
        }
    }
}
