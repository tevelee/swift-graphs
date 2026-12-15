#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func iterativeDeepeningHandlesZeroCyclesAndOverflow() {
        let graph = WeightedGraph<Int, UInt8> {
            (0, 1, 0)
            (1, 0, 0)
            (1, 2, 255)
            (2, 3, 1)
            (0, 4, 3)
            (4, 3, 2)
            (0, 3, 8)
        }
        var contourStarts = 0
        let path = graph.shortestPath(
            from: 0,
            until: { $0 == 3 },
            using: .idaStar(weight: .value, heuristic: .uniform(0)).observing(.vertexExamined) { if $0 == 0 { contourStarts += 1 } }
        )
        #expect(path?.vertices == [0, 4, 3])
        #expect(contourStarts == 3)
        #expect(graph.shortestPath(from: 2, to: 4, using: .idaStar(weight: .value, heuristic: .uniform(0))) == nil)
        #expect(graph.shortestPath(from: 0, to: 0, using: .idaStar(weight: .value, heuristic: .uniform(0)))?.edges.isEmpty == true)
    }
#endif
