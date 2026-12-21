#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    @Test func parallelOffersKeepTheirOwnEdgesThroughASharedSuffix() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 3)
            (0, 1, 1)
            (1, 2, 2)
        }
        let fare = CostDefinition<WeightedGraph<Int, UInt>, UInt>.edge { 4 - graph[$0] }
        let routes = Array(graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(minimizing: .value, fare)))
        #expect(routes.map(\.costs) == [[3, 5], [5, 3]])
        let weights: [[UInt]] = routes.map { $0.path.edges.map { graph[$0] } }
        #expect(weights == [[1, 2], [3, 2]])
        let best = graph.pathSolutions(from: 0, to: 2, using: .anytimeAStar(weight: .value, heuristic: .uniform(0)))
        #expect(Array(best).last?.path.edges == routes.first?.path.edges)
    }

    @Test func aRootLabelNeedsNoArrival() {
        let graph = WeightedGraph<Int, UInt>(vertices: [7]) {}
        let paths = graph.paretoPaths(from: 7, to: 7, using: .multiObjectiveDijkstra(minimizing: .value, .value))
        let solutions = graph.pathSolutions(from: 7, to: 7, using: .anytimeAStar(weight: .value, heuristic: .uniform(0)))
        #expect(paths.map(\.path.vertices) == [[7]])
        #expect(solutions.map(\.path.vertices) == [[7]])
    }
#endif
