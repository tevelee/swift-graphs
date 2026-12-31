#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowTotalTests {
        // At this magnitude four units separate adjacent Double values.
        private let large = 0x1p54

        private func pipes(_ units: Int) -> WeightedGraph<Int, Double> {
            WeightedGraph(edges: [(0, 1, large)] + Array(repeating: (0, 1, 1.0), count: units))
        }

        @Test(arguments: [3, 4, 8])
        func demandUsesTheShipmentsEvenWhenTheReportedTotalRoundsUp(units: Int) {
            let graph = pipes(units)
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                capacity: .value,
                unitCost: .init { edge, graph in graph[edge] == 1 ? 1 : 0 },
                demand: large + 4
            )
            #expect(result.isFeasible == (units >= 4))
            #expect(result.totalCost == Double(min(units, 4)))
            #expect(result.flowValue == large + 4)
        }

        @Test(arguments: [-1.0, 1.0])
        func oppositePricesLeaveTheSmallCharge(price: Double) {
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, -large), (0, 1, price), (0, 1, large)])
            var charges: [Double] = []
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .value).observing { event in
                    if case .iterationCompleted(let step) = event { charges.append(step.totalCost) }
                }
            )
            #expect(result.totalCost == price)
            #expect(charges == [-large, -large + price, price])
        }

        @Test func aRoundedUpRemainderDoesNotExceedDemand() {
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, 1), (0, 1, large)])
            var pushes: [Double] = []
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                demand: large,
                using: .successiveShortestPaths(capacity: .value, unitCost: .value).observing { event in
                    if case .pathAugmentationStarted(let path) = event { pushes.append(path.flow) }
                }
            )
            #expect(result.isFeasible)
            #expect(pushes.map { Int64($0) }.reduce(0, +) == Int64(large))
        }

        @Test func theSmallestShipmentBreaksAHalfwayTie() {
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, large), (0, 1, 2), (0, 1, .leastNonzeroMagnitude)])
            let result = graph.maximumFlow(from: 0, to: 1, using: .dinic(capacity: .value))
            #expect(result.flowValue == large.nextUp)
        }

        @Test func aFiniteDemandCanUseTheEntireFloatingPointRange() {
            let graph = WeightedGraph<Int, Double>(edges: [
                (0, 1, 0x1.0000000000001p1023), (0, 1, 0x1p970), (0, 1, .greatestFiniteMagnitude),
            ])
            let result = graph.minimumCostFlow(from: 0, to: 1, capacity: .value, unitCost: .uniform(0), demand: .greatestFiniteMagnitude)
            #expect(result.isFeasible)
            #expect(result.flowValue == .greatestFiniteMagnitude)
        }

        @Test func maximumFlowRetainsSmallShipments() {
            let graph = pipes(8)
            let expected = large + 8
            #expect(graph.maximumFlow(from: 0, to: 1, using: .dinic(capacity: .value)).flowValue == expected)
            #expect(graph.maximumFlow(from: 0, to: 1, using: .edmondsKarp(capacity: .value)).flowValue == expected)
            #expect(graph.maximumFlow(from: 0, to: 1, using: .fordFulkerson(capacity: .value)).flowValue == expected)
            var totals: [Double] = []
            let result = graph.minimumCostFlow(
                from: 0,
                to: 1,
                using: .successiveShortestPaths(capacity: .value, unitCost: .uniform(0)).observing { event in
                    if case .iterationCompleted(let step) = event { totals.append(step.totalFlow) }
                }
            )
            #expect(result.flowValue == expected)
            #expect(totals == (0 ... 8).map { large + Double($0) })
        }
    }
#endif
