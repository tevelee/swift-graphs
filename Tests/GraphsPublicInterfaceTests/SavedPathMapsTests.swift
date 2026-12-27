import Graphs
import Testing

@Test func projectsSavedLabels() {
    let result = SingleSourceShortestPaths<Int, Int, Int>(
        source: 0,
        distances: [0: .finite(0), 1: .finite(2), 2: .infinite],
        predecessors: [1: 4],
        hasNegativeCycle: false
    )
    #expect(result.distanceMap[2] == .infinite && result.distanceMap[3] == nil)
    #expect(result.predecessorMap[1] == 4 && result.predecessorMap[0] == nil)
}

@Test func boundMapsPreserveSavedLabels() {
    let graph = InlineGraph(edges: [(0, 1), (2, 2)])
    let edge = SimpleEdge(source: 0, destination: 1)
    func values<Value>(_ map: some PropertyMap<Int, Value>) -> [Value] {
        (0 ... 3).map { map[$0] }
    }

    for status in [ShortestPathStatus.complete, .incomplete, .negativeCycle] {
        let saved = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1), 2: .infinite],
            predecessors: [1: edge],
            hasNegativeCycle: status == .negativeCycle,
            isComplete: status != .incomplete
        )
        let bound = saved.bound(to: graph)
        #expect(values(bound.distanceMap) == values(saved.distanceMap))
        #expect(values(bound.predecessorMap) == values(saved.predecessorMap))
    }
}
