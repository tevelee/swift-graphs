#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func concreteAndSharedSelectorsProjectTheSameSearchEvents() {
        typealias Cases = Dijkstra<WeightedGraph<Int, UInt>, UInt>.EventCases
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 2, 5)
            (1, 2, 2)
            (2, 0, 1)
        }
        var vertices: [Int] = []
        var edges: [UInt] = []
        var costs: [UInt] = []
        var shared: [UInt] = []
        let distances = graph.shortestDistances(
            from: 0,
            using: .dijkstra(weight: .value)
                .observing(Cases.vertexExamined) { vertices.append($0) }
                .observing(Cases.edgeExamined) { edges.append(graph[$0]) }
                .observing(Cases.edgeRelaxed) { costs.append($0.newCost) }
                .observing(.edgeRelaxed) { shared.append($0.newCost) }
        )
        #expect(distances[2] == 3)
        #expect(vertices == [0, 1, 2])
        #expect(edges == [1, 5, 2, 1])
        #expect(costs == [1, 5, 3])
        #expect(costs == shared)
    }
#endif
