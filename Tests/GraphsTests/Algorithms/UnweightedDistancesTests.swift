import Graphs
import Testing

private struct UnweightedDistancesTests {
    @Test func distancesCountEdgesInTheReachableComponent() {
        var graph = AdjacencyList()
        let start = graph.addVertex()
        let left = graph.addVertex()
        let right = graph.addVertex()
        let finish = graph.addVertex()
        let isolated = graph.addVertex()
        graph.addEdge(from: start, to: start)
        graph.addEdge(from: start, to: left)
        graph.addEdge(from: start, to: right)
        graph.addEdge(from: left, to: right)
        graph.addEdge(from: right, to: start)
        graph.addEdge(from: right, to: finish)

        #expect(graph.unweightedDistances(from: start) == [start: 0, left: 1, right: 1, finish: 2])
        #expect(graph.unweightedDistances(from: isolated) == [isolated: 0])
    }
}
