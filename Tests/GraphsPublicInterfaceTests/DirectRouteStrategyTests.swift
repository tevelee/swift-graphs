import Graphs
import Testing

struct DirectRouteStrategyTests {
    private typealias Network = InlineGraph<Int, SimpleEdge<Int>>

    @Test func configuredObserversSeeOneSearchAndNoReplay() {
        let graph = Network(edges: [(0, 1), (0, 2), (1, 3), (1, 3), (2, 3)])
        let bfs = BreadthFirstSearch<Network>()
        var counted: [Int] = []
        let counter = bfs.observing(.vertexExamined) { counted.append($0) }
        let count = counter.shortestPathCount(from: 0, to: 3, in: graph)
        #expect(count == 3)
        #expect(counted.sorted() == [0, 1, 2])

        var saved: [Int] = []
        let search = bfs.recordingAllPredecessors().observing(.vertexExamined) { saved.append($0) }
        let row = search.shortestPaths(from: 0, in: graph)
        #expect(row.isComplete)
        #expect(row.pathCount(to: 3, in: graph) == count)
        #expect(row.allPaths(to: 3, in: graph).count == 3)
        #expect(saved.sorted() == [0, 1, 2, 3])
    }

    @Test func parallelRoutesRespectTheCountTypeAndExpansionLimit() {
        let graph = Network(edges: Array(repeating: (0, 1), count: 256))
        let bfs = BreadthFirstSearch<Network>()
        #expect(bfs.shortestPathCount(from: 0, to: 1, in: graph) == 256)
        #expect(bfs.shortestPathCount(from: 0, to: 1, as: UInt8.self, in: graph) == nil)
        #expect(bfs.shortestPathCount(from: 1, to: 0, in: graph) == 0)
        let limited = bfs.stoppingAfterExpanding(0)
        #expect(limited.shortestPathCount(from: 0, to: 1, in: graph) == nil)
        #expect(!limited.recordingAllPredecessors().shortestPaths(from: 0, in: graph).isComplete)
    }

    @Test func aGenericStrategyKeepsItsObservationTakingMethodReference() {
        func check<S: SingleSourceAllShortestPathsAlgorithm>(_ strategy: S, in graph: Network) where S.Graph == Network {
            let run = strategy.shortestPaths
            let explicit = run(0, graph, nil)
            let direct = strategy.shortestPaths(from: 0, in: graph)
            #expect(explicit.predecessors == direct.predecessors)
            #expect(explicit.distances == direct.distances)
        }
        let graph = Network(edges: [(0, 1), (0, 2), (1, 2)])
        check(BreadthFirstSearch<Network>().recordingAllPredecessors(), in: graph)
    }
}
