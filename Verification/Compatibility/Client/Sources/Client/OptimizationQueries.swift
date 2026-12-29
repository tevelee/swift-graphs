#if FULL
    import Graphs

    // Only the helper that enumerates all edges needs an explicit listing.
    func optimizationQueries() {
        func maximum<A: MaximumFlowAlgorithm>(_ graph: A.Graph, using strategy: A) -> Int
        where A.Graph: EdgeListGraph, A.Graph.VertexDescriptor == Int, A.Flow == Int {
            let transfer = graph.flow(from: 0, to: 2)
            let result = transfer.maximum(using: strategy)
            var amounts = DictionaryPropertyMap<A.Graph.EdgeDescriptor, Int>(defaultValue: -1)
            let total = transfer.maximum(storingEdgeFlowsIn: &amounts, using: strategy)
            precondition(result.flowValue == total && graph.edges().allSatisfy { amounts[$0] == result.flow(through: $0) })
            return total
        }

        func cheapest<A: MinimumCostFlowAlgorithm>(_ graph: A.Graph, using strategy: A) -> Int
        where A.Graph.VertexDescriptor == Int, A.Value == Int {
            graph.flow(from: 0, to: 2).minimumCost(using: strategy).totalCost
        }

        func cut<A: MinimumCutAlgorithm>(_ graph: A.Graph, using strategy: A) -> A.Weight? {
            graph.minimumCut(using: strategy)?.cutWeight
        }

        func tree<A: SpanningTreeEdgesAlgorithm>(_ graph: A.Graph, using strategy: A) -> [A.Graph.EdgeDescriptor] {
            Array(graph.spanningTreeEdges(using: strategy))
        }

        typealias Network = WeightedGraph<Int, Int>
        let graph = Network {
            (0, 1, 3)
            (0, 2, 1)
            (1, 2, 2)
        }
        let capacity: CostDefinition<Network, Int> = .value
        precondition(maximum(graph, using: Dinic(capacity: capacity)) == 3)
        precondition(cheapest(graph, using: SuccessiveShortestPaths(capacity: capacity, unitCost: .uniform(1))) == 5)
        precondition(cut(graph, using: StoerWagner(weight: capacity)) == 3)
        precondition(tree(graph, using: Kruskal(weight: capacity)).count == 2)
        print("Verified \(#function)")
    }
#endif
