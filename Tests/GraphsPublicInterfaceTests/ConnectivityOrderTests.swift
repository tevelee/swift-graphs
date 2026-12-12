import Graphs
import Testing

struct ConnectivityOrderTests {
    @Test(arguments: [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]])
    func pathsAndForksHaveStableAnswers(order: [Int]) {
        for (edges, rooted) in [([(0, 1), (1, 2)], true), ([(0, 1), (0, 2)], true), ([(0, 1), (2, 1)], false)] {
            var graph = AdjacencyList()
            let vertices = Dictionary(uniqueKeysWithValues: order.map { ($0, graph.addVertex()) })
            for (source, destination) in edges {
                graph.addEdge(from: vertices[source]!, to: vertices[destination]!)
            }
            #expect(graph.isConnected())
            #expect(graph.isConnected(using: .bfs()))
            #expect(graph.isTree() == rooted)
            #expect(graph.isTree(using: .bfs()) == rooted)
            #expect(graph.isTree(using: .singlePass()) == rooted)
            #expect(graph.undirected().isTree())
        }
    }

    @Test func explicitStartStillChecksDirectedReachability() {
        var graph = AdjacencyList()
        let sink = graph.addVertex()
        let source = graph.addVertex()
        graph.addEdge(from: source, to: sink)
        #expect(graph.isConnected())
        #expect(!graph.isConnected(using: .traversing(using: .bfs(), startingVertex: sink)))
        #expect(graph.isConnected(using: .traversing(using: .bfs(), startingVertex: source)))
    }
}
