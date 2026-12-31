#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowObservationTests {
        private typealias Edge = SimpleEdge<Int>
        private typealias Network = InlineGraph<Int, Edge>

        private let middle = Edge(source: 1, destination: 2)

        // The first two units use 0 → 1 → 2 → 5. Sending the third requires
        // undoing one of the two identical 1 → 2 occurrences.
        private let graph = InlineGraph(edges: [
            (0, 1), (0, 1), (1, 2), (1, 2), (2, 5), (2, 5),
            (0, 3), (3, 7), (7, 2), (1, 4), (4, 6), (6, 5),
        ])

        @Test(arguments: [false, true])
        func updatesTrackDescriptorTotalsWhenOneOccurrenceIsUndone(writeMap: Bool) throws {
            var updates: [Edge: [UInt]] = [:]

            func check(_ algorithm: some MaximumFlowAlgorithm<Network, UInt>) throws {
                updates.removeAll()
                if writeMap {
                    var flows = DictionaryPropertyMap<Edge, UInt>(defaultValue: 99)
                    let total = graph.maximumFlow(from: 0, to: 5, storingEdgeFlowsIn: &flows, using: algorithm)
                    #expect(total == 3)
                    for edge in Set(graph.edges()) { #expect(updates[edge]?.last == flows[edge]) }
                } else {
                    let result = graph.maximumFlow(from: 0, to: 5, using: algorithm)
                    #expect(result.flowValue == 3)
                    try result.verify(in: graph, from: 0, to: 5, capacity: .uniform(1))
                    for edge in Set(graph.edges()) { #expect(updates[edge]?.last == result.flow(through: edge)) }
                }
                #expect(updates[middle] == [1, 2, 1])
            }

            try check(
                EdmondsKarp<Network, UInt>(capacity: .uniform(1)).observing { event in
                    if case .flowUpdated(let update) = event { updates[update.edge, default: []].append(update.flow) }
                }
            )
            let ford = FordFulkerson<Network, UInt>(capacity: .uniform(1))
            for strategy in [ford, ford.augmentingPaths(using: .dfs())] {
                try check(
                    strategy.observing { event in
                        if case .flowUpdated(let update) = event { updates[update.edge, default: []].append(update.flow) }
                    }
                )
            }
        }

        @Test(arguments: [true, false])
        func reroutingALargeFlowLeavesTheSmallParallelShipment(shared: Bool) {
            struct Pipe: EdgeProtocol, Hashable {
                let source: Int
                let destination: Int
                let limit: Double

                init(_ source: Int, _ destination: Int, _ limit: Double) {
                    self.source = source
                    self.destination = destination
                    self.limit = limit
                }
            }

            // The first two paths send large and 1 through two parallel pipes.
            // Reroute the first through 1 → 4 → 6 → 5. The second still carries one unit.
            let large = 0x1p54
            let pipe = Pipe(1, 2, large)
            let second = shared ? pipe : Pipe(1, 2, 2 * large)
            let expected = shared ? [large, large, 1] : [large, 0]
            let pipes = InlineGraph(edges: [
                Pipe(0, 1, large), Pipe(0, 1, 1), pipe, second, Pipe(2, 5, large), Pipe(2, 5, 1),
                Pipe(0, 3, large), Pipe(3, 7, large), Pipe(7, 2, large), Pipe(1, 4, large), Pipe(4, 6, large), Pipe(6, 5, large),
            ])
            let capacity = CostDefinition<InlineGraph<Int, Pipe>, Double>.edge { $0.limit }
            var totals: [Double] = []
            let cheapest = pipes.minimumCostFlow(
                from: 0,
                to: 5,
                using: .successiveShortestPaths(capacity: capacity, unitCost: .uniform(1))
                    .observing(.cases().flowUpdated) { if $0.edge == pipe { totals.append($0.flow) } }
            )
            #expect(cheapest.flow(through: second) == 1)
            #expect(totals == expected)

            func check(_ strategy: some MaximumFlowAlgorithm<InlineGraph<Int, Pipe>, Double>) {
                totals.removeAll()
                let result = pipes.maximumFlow(from: 0, to: 5, using: strategy)
                #expect(result.flow(through: second) == 1)
                #expect(totals == expected)
            }
            check(.edmondsKarp(capacity: capacity).observing(.cases().flowUpdated) { if $0.edge == pipe { totals.append($0.flow) } })
            check(.fordFulkerson(capacity: capacity).observing(.cases().flowUpdated) { if $0.edge == pipe { totals.append($0.flow) } })
        }

        @Test func smallForwardPushesAccumulateOnTheSecondOccurrence() {
            let large = 0x1p54
            let pipes = InlineGraph(edges: [(0, 1), (1, 2), (1, 2), (3, 1)] + Array(repeating: (0, 3), count: 8))
            let capacity = CostDefinition<Network, Double>.edge { $0.destination == 3 ? 1 : large }
            // The first occurrence is full. The second receives eight individual units.
            // Adding each unit directly to the rounded total would lose all eight.
            let expected = (0 ... 8).map { large + Double($0) }
            var totals: [Double] = []
            let plain = pipes.minimumCostFlow(from: 0, to: 2, capacity: capacity, unitCost: .uniform(1))
            let observed = pipes.minimumCostFlow(
                from: 0,
                to: 2,
                using: .successiveShortestPaths(capacity: capacity, unitCost: .uniform(1))
                    .observing(.cases().flowUpdated) { if $0.edge == middle { totals.append($0.flow) } }
            )
            #expect(plain.flow(through: middle) == large + 8)
            #expect(observed.edgeFlows == plain.edgeFlows)
            #expect(totals == expected)

            func check(_ strategy: some MaximumFlowAlgorithm<Network, Double>) {
                totals.removeAll()
                let result = pipes.maximumFlow(from: 0, to: 2, using: strategy)
                #expect(result.flow(through: middle) == large + 8)
                #expect(totals == expected)
            }
            check(.edmondsKarp(capacity: capacity).observing(.cases().flowUpdated) { if $0.edge == middle { totals.append($0.flow) } })
            check(.fordFulkerson(capacity: capacity).observing(.cases().flowUpdated) { if $0.edge == middle { totals.append($0.flow) } })
        }

        @Test func onlyEqualDescriptorsShareAnUpdateTotal() {
            struct Pipe: EdgeProtocol, Hashable {
                let source: Int
                let destination: Int
                let id: Int
            }
            let a = Pipe(source: 0, destination: 1, id: 0)
            let b = Pipe(source: 0, destination: 1, id: 1)
            let reverse = Pipe(source: 1, destination: 0, id: 2)
            let pipes = InlineGraph(edges: [a, b, a, reverse])
            var updates: [Pipe: [Int]] = [:]
            let result = pipes.maximumFlow(
                from: 0,
                to: 1,
                using: .edmondsKarp(capacity: .uniform(2)).observing { event in
                    if case .flowUpdated(let update) = event { updates[update.edge, default: []].append(update.flow) }
                }
            )
            #expect(updates == [a: [2, 4], b: [2]])
            #expect(result.edgeFlows == [a: 4, b: 2, reverse: 0])
        }

        @Test func minimumCostSelectorsTrackReroutingWhenDemandExceedsCapacity() {
            var backwardSteps: [Int] = []
            var edgeTotals: [Int] = []
            var delivered: [Int] = []
            var costs: [Int] = []
            let result = graph.minimumCostFlow(
                from: 0,
                to: 5,
                demand: 4,
                using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .uniform(1))
                    .observing(.cases().pathAugmentationStarted) { path in
                        backwardSteps.append(path.edges.filter { $0 == nil }.count)
                    }
                    .observing(.cases().flowUpdated) { update in
                        if update.edge == middle { edgeTotals.append(update.flow) }
                    }
                    .observing(.cases().iterationCompleted) { totals in
                        delivered.append(totals.totalFlow)
                        costs.append(totals.totalCost)
                    }
            )
            #expect(!result.isFeasible)
            #expect(result.flowValue == 3)
            #expect(result.totalCost == 11)
            #expect(backwardSteps == [0, 0, 1])
            #expect(edgeTotals == [1, 2, 1])
            #expect(delivered == [1, 2, 3])
            #expect(costs == [3, 6, 11])
        }

        @Test func minimumCostReportsTotalsAndDinicReportsEachPush() {
            var totals: [Int] = []
            let cheapest = graph.minimumCostFlow(
                from: 0,
                to: 5,
                using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .uniform(1)).observing { event in
                    if case .flowUpdated(let update) = event, update.edge == middle { totals.append(update.flow) }
                }
            )
            #expect(cheapest.flowValue == 3)
            #expect(cheapest.flow(through: middle) == 1)
            #expect(totals == [1, 2, 1])

            var pushes: [Int] = []
            let blocking = graph.maximumFlow(
                from: 0,
                to: 5,
                using: .dinic(capacity: .uniform(1)).observing { event in
                    if case .flowUpdated(let update) = event, update.edge == middle { pushes.append(update.flow) }
                }
            )
            #expect(blocking.flowValue == 3)
            #expect(blocking.flow(through: middle) == 1)
            #expect(pushes == [1, 1, 1])
        }
    }
#endif
