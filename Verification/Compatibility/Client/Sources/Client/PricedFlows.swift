import Graphs

private struct SavedDelivery: MinimumCostFlowAlgorithm {
    typealias Graph = WeightedGraph<Int, Int>
    typealias Event = Never
    typealias Value = Int

    let result: MinimumCostFlowResult<Int, Graph.EdgeDescriptor, Int>

    func minimumCostFlow(
        from source: Int,
        to sink: Int,
        demand: Int?,
        in graph: Graph,
        observation: AlgorithmObservation<Never>?
    ) -> MinimumCostFlowResult<Int, Graph.EdgeDescriptor, Int> {
        result
    }
}

func pricedFlows() {
    // A client using the listing explicitly can keep that constraint on its own helper.
    func assignments<A: MinimumCostFlowAlgorithm>(_ graph: A.Graph, using strategy: A) -> [A.Value]
    where A.Graph: EdgeListGraph, A.Graph.VertexDescriptor == Int {
        let saved = strategy.minimumCostFlow(from: 0, to: 1, demand: nil, in: graph, observation: nil)
        return graph.edges().map { saved.flow(through: $0) }
    }
    let pipes = WeightedGraph<Int, Int> { (0, 1, 5) }
    let saved = SavedDelivery(result: .init(flowValue: 3, totalCost: 15, edgeFlows: [pipes.edge(from: 0, to: 1)!: 3], isFeasible: true))
    precondition(assignments(pipes, using: saved) == [3])

    func shared<T: Sendable>(_ result: T) -> T { result }

    let result = MinimumCostFlowResult<String, Int, Int>(flowValue: 3, totalCost: 15, edgeFlows: [7: 3], isFeasible: true)
    let copy = shared(result)
    precondition(copy.isFeasible && copy.flowValue == 3 && copy.totalCost == 15)
    precondition(copy.flow(through: 7) == 3 && copy.flow(through: 8) == 0)
    print("Verified \(#function)")
}
