import Graphs

func scheduleBatches() {
    func batches(_ result: TopologicalGenerationsResult<Int>) -> [[Int]]? {
        guard case .generations(let batches) = result else { return nil }
        return batches
    }

    precondition(batches(.generations([[0], [1]])) == [[0], [1]])
    precondition(batches(.cycle([1])) == nil)
    #if !CORE
        let graph = InlineGraph(edges: [(0, 1)])
        let order = TopologicalSortResult(sortedVertices: [0, 1])
        precondition(batches(order.generationsResult(in: graph)) == [[0], [1]])
        let loop = InlineGraph(edges: [(0, 0)])
        precondition(batches(loop.topologicalSort().generationsResult(in: loop)) == nil)
    #endif
    print("Verified \(#function)")
}
