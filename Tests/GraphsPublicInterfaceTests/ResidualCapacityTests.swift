#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct ResidualCapacityTests {
        // One unit is half the gap to the preceding Double.
        private let large = 0x1p54

        @Test(arguments: [true, false])
        func sharedPipeRespectsEveryShipment(smallFirst: Bool) throws {
            let units = Array(repeating: (1, 2, 1.0), count: 8)
            let main = [(1, 2, large)]
            let limit = smallFirst ? large : large + 8
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, limit)] + (smallFirst ? units + main : main + units))
            let pipe = try #require(graph.outgoingEdges(of: 0).first { _ in true })
            let results = [
                graph.maximumFlow(from: 0, to: 2, using: .dinic(capacity: .value)),
                graph.maximumFlow(from: 0, to: 2, using: .edmondsKarp(capacity: .value)),
                graph.maximumFlow(from: 0, to: 2, using: .fordFulkerson(capacity: .value)),
            ]
            for result in results {
                #expect(result.flowValue == limit)
                #expect(result.flow(through: pipe) == limit)
                #expect(result.residualCapacity(of: pipe) == 0)
                #expect(result.cutEdges == [pipe])
            }
            let priced = graph.minimumCostFlow(from: 0, to: 2, capacity: .value, unitCost: .uniform(1), demand: large + 4)
            #expect(priced.isFeasible == !smallFirst)
            #expect(priced.flowValue == min(limit, large + 4))
            #expect(priced.flow(through: pipe) == priced.flowValue)
            #expect(priced.totalCost == 2 * priced.flowValue)
        }

        @Test func anUnrepresentableRemainderCannotBeRoundedUpForAPush() {
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, large), (1, 2, 1), (1, 2, large)])
            var shipped: Int64 = 0
            let result = graph.minimumCostFlow(
                from: 0,
                to: 2,
                using: .successiveShortestPaths(capacity: .value, unitCost: .uniform(0)).observing { event in
                    if case .pathAugmentationStarted(let path) = event { shipped += Int64(path.flow) }
                }
            )
            #expect(shipped == Int64(large))
            #expect(result.flowValue == large)
        }

        @Test func undoingSmallShipmentsCannotReuseTheSameBackwardCapacity() throws {
            // The first shipment fills 0→1→2→7. Every later one must undo
            // flow on 1→2 to reach the other exits from vertex 1.
            let spare = large + 8
            let edges = [
                (0, 1, large), (1, 2, large), (2, 7, large),
                (0, 3, spare), (3, 4, spare), (4, 2, spare),
                (1, 5, spare), (5, 6, spare),
            ]
            let graph = WeightedGraph<Int, Double>(edges: edges + Array(repeating: (6, 7, 1), count: 8) + [(6, 7, large)])
            let link = try #require(graph.outgoingEdges(of: 1).first { graph.destination(of: $0) == 2 })
            let flow = graph.maximumFlow(from: 0, to: 7, using: .edmondsKarp(capacity: .value))
            #expect(flow.flowValue == 2 * large)
            #expect(flow.flow(through: link) == 0)
            #expect(flow.residualCapacity(of: link) == large)
            let priced = graph.minimumCostFlow(from: 0, to: 7, capacity: .value, unitCost: .uniform(1))
            #expect(priced.flowValue == 2 * large)
            #expect(priced.flow(through: link) == 0)
            #expect(priced.totalCost == 8 * large)
        }

        @Test func aPartlyUsedPipeRetainsItsRemainingCapacity() throws {
            let graph = WeightedGraph<Int, Double>(edges: [(0, 1, large)] + Array(repeating: (1, 2, 1), count: 4))
            let pipe = try #require(graph.outgoingEdges(of: 0).first { _ in true })
            let result = graph.maximumFlow(from: 0, to: 2, using: .dinic(capacity: .value))
            #expect(result.residualCapacity(of: pipe) == large - 4)
        }
    }
#endif
