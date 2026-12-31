#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct RepeatedFlowTests {
        @Test func equalPipesAgreeWithTheTotalAndFinalUpdate() {
            let live = SimpleEdge(source: 0, destination: 1)
            let idle = SimpleEdge(source: 2, destination: 3)
            let network = InlineGraph(edges: Array(repeating: (0, 1), count: 10) + Array(repeating: (2, 3), count: 10))

            func check(_ strategy: some MaximumFlowAlgorithm<InlineGraph<Int, SimpleEdge<Int>>, Double>) {
                let flow = network.maximumFlow(from: 0, to: 1, using: strategy)
                #expect(flow.flowValue == 1)
                #expect(flow.flow(through: live) == 1)
                #expect(flow.residualCapacity(of: idle) == 1)
                #expect(flow.cutEdges == Array(repeating: live, count: 10))
                var loads = DictionaryPropertyMap<SimpleEdge<Int>, Double>(defaultValue: -1)
                let total = network.maximumFlow(from: 0, to: 1, storingEdgeFlowsIn: &loads, using: strategy)
                #expect(total == 1)
                #expect(loads[live] == 1)
                #expect(loads[idle] == 0)
            }

            var latest = 0.0
            check(
                .edmondsKarp(capacity: .uniform(0.1)).observing { event in
                    if case .flowUpdated(let update) = event { latest = update.flow }
                }
            )
            #expect(latest == 1)
            check(.fordFulkerson(capacity: .uniform(0.1)))
            check(.dinic(capacity: .uniform(0.1)))
        }

        @Test func combineOccurrencesBeforeRoundingAPartlyUsedPipe() {
            let large = 0x1p54
            let pipe = SimpleEdge(source: 0, destination: 1)
            let graph = InlineGraph(edges: [(0, 1), (0, 1), (1, 2), (1, 3), (3, 2), (1, 4), (4, 2)])
            let capacities: CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, Double> = .edge { edge in
                switch edge.destination {
                    case 3: 2
                    case 4: .leastNonzeroMagnitude
                    default: large
                }
            }
            // The second pipe carries 2 plus the smallest Double. Rounding it first loses the tie breaker.
            let flow = graph.maximumFlow(from: 0, to: 2, using: .dinic(capacity: capacities))
            #expect(flow.flowValue == large.nextUp)
            #expect(flow.flow(through: pipe) == large.nextUp)

            // Without the direct exit, the same tie occurs in the unused capacity.
            let limited = InlineGraph(edges: [(0, 1), (0, 1), (1, 3), (3, 2), (1, 4), (4, 2)])
            let partial = limited.maximumFlow(from: 0, to: 2, using: .dinic(capacity: capacities))
            #expect(partial.residualCapacity(of: pipe) == (2 * large).nextDown)
        }
    }
#endif
