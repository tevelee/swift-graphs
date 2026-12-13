import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func uniformCostSkipsSettledDestinationsAndSharesSettledPaths() {
        let graph = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (1, 3)])
        var reads: [Int] = []
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            reads.append(edge.destination)
            return 1
        }
        let dijkstra = DijkstraSearch(edgeWeight: weight).excluding([3]).withinCost(2)
        let uniform = dijkstra.skippingSettledDestinations()
        let visits = graph.search(from: 0, using: uniform)
        let saved = visits.settledPaths()
        #expect(saved.distance(to: 1) == 1)
        #expect(reads == [1, 2])
        #expect(saved.path(to: 2, in: graph)?.vertices == [0, 1, 2])
        #expect(saved.distance(to: 3) == nil)
        #expect(reads == [1, 2])
        reads.removeAll()
        #expect(graph.search(from: 0, using: dijkstra).map(\.currentVertex) == [0, 1, 2])
        #expect(reads == [1, 0, 2])
        let named = graph.search(from: 0, using: .uniformCostSearch(weight: weight).excluding([3])).settledPaths()
        #expect(named.distance(to: 2) == 2)
        #expect(graph.search(from: 0, using: dijkstra.stoppingAfterExpanding(1).skippingSettledDestinations()).map(\.currentVertex) == [0])
    }
#endif
