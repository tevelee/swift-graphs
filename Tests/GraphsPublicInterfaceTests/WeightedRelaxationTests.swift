#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func improvingAnOfferPreservesTheOldVisitAndTheFirstEqualEdge() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 2, 9)
            (0, 1, 1)
            (1, 2, 3)
            (1, 2, 3)
        }
        let direct = Array(graph.outgoingEdges(of: 0))[0]
        let first = Array(graph.outgoingEdges(of: 1))[0]
        let dijkstra = Array(graph.search(from: 0, using: .dijkstra(weight: .value)))
        let uniform = Array(graph.search(from: 0, using: .uniformCostSearch(weight: .value)))
        let informed = Array(graph.search(from: 0, using: .aStar(weight: .value, heuristic: .uniform(0))))
        for arrivals in [
            dijkstra.map { $0.predecessorEdge(of: 2) },
            uniform.map { $0.predecessorEdge(of: 2) },
            informed.map { $0.predecessorEdge(of: 2) },
        ] {
            #expect(arrivals == [direct, first, first])
        }
    }
#endif
