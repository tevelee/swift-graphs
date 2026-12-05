import Graphs
import Testing

private struct ReachableVerticesTests {
    @Test func sourcesCanShareDescendantsAndCycles() {
        let edges = [0: [1, 1], 1: [0, 3], 2: [1], 3: [3]]
        let graph = LazyIncidenceGraph { (vertex: Int) in edges[vertex, default: []] }
        #expect(graph.reachableVertices(from: 0) == [0, 1, 3])
        #expect(graph.reachableVertices(fromAnyOf: [2, 0, 2, 4]) == [0, 1, 2, 3, 4])
        #expect(graph.reachableVertices(fromAnyOf: [Int]()).isEmpty)
    }
}
