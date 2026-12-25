import Graphs
import Testing

@Test func depthFirstStrategiesAlsoCollectTraversals() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
    let strategy = DepthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().excluding([2]).withinDepth(2)
    let visits = graph.search(from: 0, using: strategy)
    #expect(visits.map(\.currentVertex) == [3, 1, 0])
    #expect(graph.traverse(from: 0, using: strategy).vertices == [0, 1, 3])
    let iterative = IterativelyDeepeningDepthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().excluding([2])
    #expect(graph.traverse(from: 0, using: iterative).vertices == [0, 1, 3])
    #expect(graph.search(from: 0, using: iterative).map(\.currentVertex) == [0, 1, 3])
    let ordered = OrderedDepthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>(order: .postorder).excluding([2])
    #expect(graph.traverse(from: 0, using: ordered).vertices == Array(graph.search(from: 0, using: ordered)))
    #expect(graph.traverse(from: 0, using: ordered).vertices == [3, 1, 0])
}

@Test func searchTreeSnapshotsShareCurrentPathQueries() throws {
    let graph = InlineGraph(edges: [(0, 1), (1, 2), (0, 2)])
    func route(_ snapshot: some SearchTreeVisit<Int, SimpleEdge<Int>>) -> [Int] {
        snapshot.vertices(in: graph)
    }
    let dfs = try #require(graph.search(from: 0, using: .dfs()).first { $0.currentVertex == 2 })
    let bfs = try #require(graph.search(from: 0, using: .bfs()).first { $0.currentVertex == 2 })
    #expect(route(dfs) == [0, 1, 2])
    #expect(route(bfs) == [0, 2])
    #expect(dfs.source == bfs.source)
    let labels = dfs.propertyMap[dfs.currentVertex]
    #expect(labels[dfs.depthProperty] == dfs.depth())
    #expect(labels[dfs.discoveryTimeProperty] == dfs.discoveryTime(of: dfs.currentVertex))
    #expect(labels[dfs.finishTimeProperty] == dfs.finishTime(of: dfs.currentVertex))
    #expect(labels[dfs.predecessorEdgeProperty] == dfs.predecessorEdge(of: dfs.currentVertex))
    #expect(dfs.hasPath(to: 0))
    #expect(!dfs.hasPath(to: 99))
    #expect(dfs.edges(in: graph) == dfs.path(in: graph).map(\.edge))
    #expect(dfs.predecessor(in: graph) == 1)
    #expect(dfs.predecessorEdge() == dfs.edges(in: graph).last)
    #expect(dfs.predecessorEdge(of: 0) == nil)
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        let dijkstra = try #require(graph.search(from: 0, using: .dijkstra(weight: .unit)).first { $0.currentVertex == 2 })
        let star = try #require(graph.search(from: 0, using: .aStar(weight: .unit, heuristic: .uniform(0))).first { $0.currentVertex == 2 })
        #expect(route(dijkstra) == route(bfs))
        #expect(route(star) == route(bfs))
    #endif
}
