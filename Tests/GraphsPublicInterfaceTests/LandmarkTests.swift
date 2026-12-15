#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func directedLandmarksBoundEveryEdge() {
        let graph = WeightedGraph<Int, UInt>(vertices: [5]) {
            (0, 1, 3)
            (0, 2, 1)
            (2, 1, 1)
            (1, 3, 7)
            (3, 4, 0)
            (1, 5, 0)
        }
        let index = graph.landmarks([0, 4, 0], weight: .value)
        let target = index.heuristic(to: 3)
        #expect(target.estimatedCost(0, graph) == 9)
        #expect(graph.landmarks([], weight: .value).heuristic(to: 3).estimatedCost(0, graph) == 0)
        for goal in graph.vertices() {
            let h = index.heuristic(to: goal)
            #expect(h.estimatedCost(goal, graph) == 0)
            for start in graph.vertices() {
                for edge in graph.outgoingEdges(of: start) {
                    guard let next = graph.destination(of: edge) else { continue }
                    #expect(h.estimatedCost(start, graph) <= graph[edge] + h.estimatedCost(next, graph))
                }
                let actual = graph.shortestDistance(from: start, to: goal, using: .aStar(weight: .value, heuristic: h))
                let expected = graph.shortestDistance(from: start, to: goal, using: .dijkstra(weight: .value))
                #expect(actual == expected)
            }
        }
    }
#endif
