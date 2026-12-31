#if FULL
    import Graphs

    func observedFlows() {
        typealias Network = WeightedGraph<Int, Double>
        let graph = Network {
            (0, 1, 0)
            (1, 2, -1)
            (2, 3, 0)
            (0, 2, 2)
            (1, 3, 3)
        }
        let crossEdge = graph.edge(from: 1, to: 2)!

        func checkMaximum<Strategy: MaximumFlowAlgorithm>(using strategy: Strategy) where Strategy.Graph == Network, Strategy.Flow == Int {
            let result = graph.maximumFlow(from: 0, to: 3, using: strategy)
            precondition(result.flowValue == 2 && result.flow(through: crossEdge) == 0)
            precondition(result.cutEdges.count == 2 && result.cutEdges.allSatisfy(result.isCutEdge))
            let verify: (Network, Int, Int, CostDefinition<Network, Int>) throws -> Void = result.verify(in:from:to:capacity:)
            do {
                try verify(graph, 0, 3, .uniform(1))
            } catch {
                preconditionFailure("Expected a maximum flow, got \(error)")
            }
            var flows = DictionaryPropertyMap<Network.EdgeDescriptor, Int>(defaultValue: -1)
            let total = graph.maximumFlow(from: 0, to: 3, storingEdgeFlowsIn: &flows, using: strategy)
            precondition(total == result.flowValue)
            precondition(graph.edges().allSatisfy { flows[$0] == result.flow(through: $0) })
        }
        checkMaximum(using: .fordFulkerson(capacity: .uniform(1)))
        checkMaximum(using: .fordFulkerson(capacity: .uniform(1)).augmentingPaths(using: .bfs()))
        checkMaximum(using: .fordFulkerson(capacity: .uniform(1)).augmentingPaths(using: .dfs()))
        checkMaximum(using: .edmondsKarp(capacity: .uniform(1)))
        checkMaximum(using: .dinic(capacity: .uniform(1)))

        // The cheapest first unit uses the cross edge. The next half-unit undoes half of that flow.
        var costs: [Double] = []
        func checkCost(using strategy: some MinimumCostFlowAlgorithm<Network, Double>) {
            let result = graph.minimumCostFlow(from: 0, to: 3, demand: 1.5, using: strategy)
            precondition(result.isFeasible && result.flowValue == 1.5)
            precondition(result.flow(through: crossEdge) == 0.5 && result.totalCost == 2)
            precondition(costs == [-1, 2])
        }
        checkCost(
            using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .value).observing { event in
                if case .iterationCompleted(let step) = event { costs.append(step.totalCost) }
            }
        )
        print("Verified \(#function)")
    }
#endif
