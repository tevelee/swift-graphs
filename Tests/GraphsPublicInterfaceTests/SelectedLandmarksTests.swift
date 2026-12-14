#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func farthestLandmarksCoverComponentsAndFractionalDistances() {
        let graph = WeightedGraph<Int, Double>(vertices: [0, 1, 2, 3]) {
            (0, 1, 0.5)
            (1, 2, 1.25)
            (2, 1, 1.25)
            (1, 0, 0.5)
        }
        let index = graph.landmarks(count: 3, weight: .nonnegative(.value))
        #expect(index.landmarks == [0, 3, 2])
        #expect(index.heuristic(to: 2).estimatedCost(0, graph) == 1.75)
        #expect(graph.landmarks(count: 8, weight: .nonnegative(.value)).landmarks.count == 4)
        #expect(graph.landmarks(count: 0, weight: .nonnegative(.value)).landmarks.isEmpty)
        #expect(graph.landmarks([2, 2, 0], weight: .nonnegative(.value)).landmarks == [2, 0])
    }
#endif
