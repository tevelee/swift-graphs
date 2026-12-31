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
