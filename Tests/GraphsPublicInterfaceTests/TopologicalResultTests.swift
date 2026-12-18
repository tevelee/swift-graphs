import Graphs
import Testing

@Test func topologicalEqualityIncludesOrderCycleFlagAndWitness() {
    typealias Result = TopologicalSortResult<Int>
    let order = Result(sortedVertices: [0, 1])
    let incomplete = Result(sortedVertices: [0, 1], hasCycle: true)
    let witnessed = Result(sortedVertices: [0, 1], hasCycle: true, cycleVertices: [2, 3])

    #expect(order != Result(sortedVertices: [1, 0]))
    #expect(order != incomplete)
    #expect(incomplete != witnessed)
    #expect(witnessed == Result(sortedVertices: [0, 1], hasCycle: true, cycleVertices: [2, 3]))
}
