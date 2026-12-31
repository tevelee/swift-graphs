#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowRoutePriceTests {
        @Test(arguments: [
            [0x1p54, 1, -0x1p54],
            [-0x1p1023, -0x1p1023, 0x1p1023, 0x1p1023, 1],
            [0x1p1023, 0x1p1023, -0x1p1023, -0x1p1023, 1],
        ])
        func compareTheWholeRouteBeforeChoosing(prices: [Double]) throws {
            // The chain costs exactly one even when a partial sum is out of range.
            let sink = prices.count
            let chain = prices.enumerated().map { ($0.offset, $0.offset + 1, $0.element) }
            for directPrice in [0.5, 1.5] {
                let graph = WeightedGraph<Int, Double>(edges: chain + [(0, sink, directPrice)])
                let direct = try #require(graph.outgoingEdges(of: 0).first { $0.destination == sink })
                let result = graph.minimumCostFlow(from: 0, to: sink, capacity: .uniform(1), unitCost: .value, demand: 1)
                #expect(result.flow(through: direct) == (directPrice < 1 ? 1 : 0))
                #expect(result.totalCost == min(1, directPrice))
            }
        }

        @Test(arguments: [0x1p54, 0x1p100, 0x1p1023])
        func routesThatRoundToTheSamePrice(large: Double) throws {
            let graph = WeightedGraph<Int, Double>(edges: [
                (0, 1, large), (0, 2, large), (1, 3, 2), (2, 3, 1),
            ])
            let cheaper = try #require(graph.outgoingEdges(of: 2).first { $0.destination == 3 })
            let result = graph.minimumCostFlow(from: 0, to: 3, capacity: .uniform(1), unitCost: .value, demand: 1)
            #expect(result.flow(through: cheaper) == 1)
            #expect(result.totalCost == large)
        }

        @Test func aBackwardArcKeepsTheEarlierCharge() throws {
            // Start with a → x. Replacing it by b → x and a → y would cost
            // 1 + H - H, which is more expensive than sending b → y directly.
            let large = 0x1p54
            let graph = WeightedGraph<String, Double>(edges: [
                ("s", "a", 0), ("s", "b", 0), ("a", "x", -large), ("a", "y", -large),
                ("b", "x", 1), ("b", "y", 0.5), ("x", "t", 0), ("y", "t", 0),
            ])
            let direct = try #require(graph.outgoingEdges(of: "b").first { $0.destination == "y" })
            let result = graph.minimumCostFlow(from: "s", to: "t", capacity: .uniform(1), unitCost: .value)
            #expect(result.flowValue == 2)
            #expect(result.flow(through: direct) == 1)
        }

        @Test func chargesKeepTheLowBitsOfTheWinningPath() {
            let large = 0x1p54
            let graph = WeightedGraph<Int, Double>(edges: [(0, 2, -large), (0, 1, large), (1, 2, 1)])
            var totals: [Double] = []
            let result = graph.minimumCostFlow(
                from: 0,
                to: 2,
                using: .successiveShortestPaths(capacity: .uniform(3), unitCost: .value).observing { event in
                    if case .iterationCompleted(let step) = event { totals.append(step.totalCost) }
                }
            )
            #expect(totals == [-3 * large, 3])
            #expect(result.totalCost == 3)
        }
    }
#endif
