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
