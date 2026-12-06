#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct EdgeCostMapTests {
        private struct Fares: PropertyMap {
            subscript(edge: SimpleEdge<Int>) -> Int {
                edge.source == 0 && edge.destination == 2 ? 10 : 1
            }
        }

        @Test func dijkstraReadsCostsFromAnExternalMap() {
            let routes = InlineGraph(edges: [(0, 2), (0, 1), (1, 2)])
            let path = routes.shortestPath(from: 0, to: 2, using: .dijkstra(weight: .map(Fares())))
            #expect(path?.vertices == [0, 1, 2])
        }
    }
#endif
