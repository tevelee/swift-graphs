import Graphs
import Testing

@Test func computesOnlyRequestedProperties() {
    let graph = InlineGraph(edges: [(1, 2), (2, 3)])
    var runs = 0
    let paths = graph.vertexMap { source in
        runs += 1
        return graph.unweightedDistances(from: source)
    }
    #expect(runs == 0)
    #expect(paths[1][3] == 2 && runs == 1)
    let costs = graph.edgeMap { $0.destination * 2 }
    #expect(costs[SimpleEdge(source: 1, destination: 2)] == 4)
    let units = graph.costs(.unit)
    #expect(units[SimpleEdge(source: 1, destination: 2)] == 1)
}
