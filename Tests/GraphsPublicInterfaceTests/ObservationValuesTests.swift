import Graphs
import Testing

@Test func reusesAnObservation() {
    var calls = 0
    let metrics = AlgorithmObservation<BreadthFirstSearch<AdjacencyList>.Event> { _ in calls += 1 }
    var graph = AdjacencyList()
    let v = graph.addVertex()
    _ = Array(graph.search(from: v, using: .bfs().observing(metrics)))
    #expect(calls == 3)
}
