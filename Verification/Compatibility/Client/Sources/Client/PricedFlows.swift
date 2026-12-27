import Graphs

func pricedFlows() {
    func shared<T: Sendable>(_ result: T) -> T { result }

    let result = MinimumCostFlowResult<String, Int, Int>(flowValue: 3, totalCost: 15, edgeFlows: [7: 3], isFeasible: true)
    let copy = shared(result)
    precondition(copy.isFeasible && copy.flowValue == 3 && copy.totalCost == 15)
    precondition(copy.flow(through: 7) == 3 && copy.flow(through: 8) == 0)
    print("Verified \(#function)")
}
