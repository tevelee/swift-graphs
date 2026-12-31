#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowChargeTests {
        @Test(arguments: [1, 2])
        func oppositeCostsReturnToRange(pairs: Int) {
            let large = 0x1p1023
            // Either one product or the sum of two charges overflows.
            let capacity = pairs == 1 ? 2.0 : 1.0
            let prices = Array(repeating: -large, count: pairs) + [1.0] + Array(repeating: large, count: pairs)
            let graph = WeightedGraph<Int, Double>(edges: prices.map { (0, 1, $0) })
            var reported: [Double] = []
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                using: .successiveShortestPaths(capacity: .uniform(capacity), unitCost: .value).observing { event in
                    if case .iterationCompleted(let step) = event { reported.append(step.totalCost) }
                }
            )
            #expect(result.totalCost == capacity)
            #expect(reported.prefix(pairs).last == -.infinity)
            #expect(reported.last == capacity)
        }

        @Test func twoHalfUnitsSurviveUnderflow() {
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, 0.5), (0, 1, 0.5)])
            let result = graph.minimumCostFlow(from: 0, to: 1, capacity: .value, unitCost: .uniform(.leastNonzeroMagnitude))
            #expect(result.totalCost == .leastNonzeroMagnitude)
        }

        @Test func switchingToWideProductsPreservesEarlierRoundingErrors() {
            let large = 0x1p54
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, -large), (0, 1, -1), (0, 1, .leastNonzeroMagnitude), (0, 1, large)])
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                capacity: .init { edge, graph in graph[edge] == .leastNonzeroMagnitude ? 0.5 : 1 },
                unitCost: .value
            )
            #expect(result.totalCost == -1)
        }

        @Test func aTinyProductBreaksAHalfwayTie() {
            let tiny = Double.leastNonzeroMagnitude
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, tiny), (0, 1, Double.ulpOfOne / 2), (0, 1, 1)])
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                capacity: .init { edge, graph in graph[edge] == tiny ? tiny : 1 },
                unitCost: .value
            )
            #expect(result.totalCost == 1.0.nextUp)
        }

        @Test func theLowBitsOfAProductCanDecideTheCost() {
            // (1 + x)(1 - x) - 1 = -x²
            let x = Double.ulpOfOne
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, -1), (0, 1, 1 + x)])
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                capacity: .init { edge, graph in graph[edge] < 0 ? 1 : 1 - x },
                unitCost: .value
            )
            #expect(result.totalCost == -x * x)
        }
    }
#endif
