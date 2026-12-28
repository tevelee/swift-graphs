#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    @Test func depthFirstAugmentationUsesReverseResidualArcs() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (1, 3), (2, 3)])
        var lengths: [Int] = []
        let flow = graph.maximumFlow(
            from: 0,
            to: 3,
            using: .fordFulkerson(capacity: .uniform(1)).augmentingPaths(using: .dfs()).observing { event in
                if case .pathAugmentationStarted(let path) = event { lengths.append(path.edges.count) }
            }
        )
        #expect(lengths == [3, 3])
        #expect(flow.flowValue == 2 && flow.flow(through: SimpleEdge(source: 1, destination: 2)) == 0)
        var breadth: [Int] = []
        let baseline = graph.maximumFlow(
            from: 0,
            to: 3,
            using: .fordFulkerson(capacity: .uniform(1)).augmentingPaths(using: .bfs()).observing { event in
                if case .pathAugmentationStarted(let path) = event { breadth.append(path.edges.count) }
            }
        )
        #expect(breadth == [2, 2] && baseline.flowValue == flow.flowValue)

        var defaultLengths: [Int] = []
        let unitFlow = graph.maximumFlow(
            from: 0,
            to: 3,
            using: .fordFulkerson(capacity: .unit).observing { event in
                if case .pathAugmentationStarted(let path) = event { defaultLengths.append(path.edges.count) }
            }
        )
        #expect(defaultLengths == breadth)
        #expect(unitFlow.flowValue == 2)
    }

    @Test func depthFirstFlowMatchesAllFourVertexCuts() {
        let arcs = [(0, 1), (0, 2), (0, 3), (1, 2), (2, 1), (1, 3), (2, 3)]
        for mask in 0 ..< 128 {
            let selected = arcs.enumerated().compactMap { i, edge in mask & (1 << i) == 0 ? nil : edge }
            let graph = InlineGraph(vertices: 0 ..< 4) { vertex in selected.filter { $0.0 == vertex }.map(\.1) }
            let cuts: [Set<Int>] = [[0], [0, 1], [0, 2], [0, 1, 2]]
            let capacities = cuts.map { cut in
                selected.filter { cut.contains($0.0) && !cut.contains($0.1) }.count
            }
            var flows = DictionaryPropertyMap<SimpleEdge<Int>, Int>(defaultValue: -1)
            let total = graph.maximumFlow(
                from: 0,
                to: 3,
                storingEdgeFlowsIn: &flows,
                using: .fordFulkerson(capacity: .uniform(1)).augmentingPaths(using: .dfs())
            )
            #expect(total == capacities.min())
        }
    }
#endif
