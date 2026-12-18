import Graphs
import Testing

@Test func iterativeDeepeningServesSearchAndTraversalWithoutChangingDFSOrder() {
    typealias Network = InlineGraph<Int, SimpleEdge<Int>>
    let graph = Network(edges: [(0, 1), (1, 2)])
    func check<A: SearchAlgorithm<Network> & TraversalAlgorithm>(_ strategy: A, expected: [Int])
    where A.SearchSequence.Element == DepthFirstSearch<Network>.Result {
        #expect(graph.search(from: 0, using: strategy).map(\.currentVertex) == expected)
        #expect(graph.traverse(from: 0, using: strategy).vertices == expected)
    }
    check(.iterativelyDeepeningDFS(), expected: [0, 1, 2])
    check(.iterativelyDeepeningDFS(maxDepth: 1), expected: [0, 1])
    #expect(graph.search(from: 0, using: .dfs()).map(\.currentVertex) == [2, 1, 0])
    #expect(graph.traverse(from: 0, using: .dfs()).vertices == [0, 1, 2])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func observedDAGStrategyServesBothExtremaAndOrderedDistances() throws {
        typealias Network = WeightedGraph<Int, Int>
        let graph = Network {
            (0, 1, -2)
            (1, 2, 1)
            (0, 2, 3)
        }
        let dag = try #require(graph.acyclicView())
        var events = 0
        func counting<A: ShortestPathAlgorithm<DAGView<Network>> & LongestPathAlgorithm & ShortestDistancesAlgorithm>(_ strategy: A) -> ObservedAlgorithm<A> {
            strategy.observing { _ in events += 1 }
        }
        let strategy = counting(.dag(weight: .value))
        #expect(dag.shortestPath(from: 0, to: 2, using: strategy)?.vertices == [0, 1, 2])
        #expect(dag.longestPath(from: 0, to: 2, using: strategy)?.vertices == [0, 2])
        #expect(dag.shortestDistances(from: 0, using: strategy) == [0: 0, 1: -2, 2: -1])
        #expect(events == 9)
    }
#endif
