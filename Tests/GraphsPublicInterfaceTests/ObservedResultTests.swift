import Graphs
import Testing

// Keep these local types inferred. Swift 6.2 reconstructs their associated types
// when emitting debug information for a client of Graphs.
struct ObservedResultTests {
    @Test func observedBipartitionPreservesTheGraphType() {
        typealias Network = InlineGraph<Int, SimpleEdge<Int>>
        let graph = Network(edges: [(0, 1), (2, 1)])
        let strategy = BFSBipartitePropertyAlgorithm<Network>.bfs()
        let view = BipartiteGraphView(graph, using: strategy.observing { _ in })
        #expect(view?.leftPartition().elements == [0, 2])
        #expect(view?.rightPartition().elements == [1])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func observedYenPreservesTheCostType() {
            func sourceCost<A: KShortestPathsAlgorithm>(for _: A) -> Cost<A.Weight> {
                .finite(.zero)
            }

            let yen = Yen<AdjacencyList, UInt>(weight: .uniform(1))
            let cost = sourceCost(for: yen.observing { _ in })
            #expect(cost == sourceCost(for: yen))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func observedCutPreservesTheResult() {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let destination = graph.addVertex()
            graph.addEdge(from: source, to: destination)

            let strategy = StoerWagner<AdjacencyList, Int>(edgeWeight: .uniform(3))
            let observed = strategy.observing { _ in }
            let cut = observed.minimumCut(in: graph)
            #expect(cut?.cutWeight == 3)
            #expect(cut?.cutEdges.count == 1)
        }
    #endif
}
