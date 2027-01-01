import Graphs
import Testing

struct SearchFactoryConsistencyTests {
    private let steps = InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4)])

    @Test func searchesAndTraversalsRespectTheSelectedOrder() {
        let bfs = Array(steps.search(from: 0, using: .bfs()).map(\.currentVertex))
        let dfs = Array(steps.search(from: 0, using: .dfs()).map(\.currentVertex))
        let postorder = Array(steps.search(from: 0, using: .dfs(order: .postorder)))
        #expect(bfs == steps.traverse(from: 0, using: .bfs()).vertices)
        #expect(dfs == postorder)
        #expect(steps.traverse(from: 0, using: .dfs()).vertices == [0, 1, 3, 4, 2])
        #expect(postorder == steps.traverse(from: 0, using: .dfs(order: .postorder)).vertices)
    }

    @Test func routesAndDistancesAgree() {
        #expect(steps.shortestPath(from: 0, to: 4, using: .bfs()) == steps.shortestPath(from: 0, to: 4))
        #expect(steps.shortestDistance(from: 0, to: 4, using: .bfs()) == 3)
        #expect(steps.shortestDistances(from: 0, using: .bfs())[4] == 3)
        #expect(steps.shortestPaths(from: 0, using: .bfs()).distance(to: 4) == .finite(3))
        #expect(steps.shortestPathCount(from: 0, to: 4, using: .bfs()) == 2)
        #expect(steps.allShortestPaths(from: 0, to: 4, using: .bfs().recordingAllPredecessors()).count == 2)
        let pairs = steps.shortestPathsForAllPairs(using: .bfs().allPairs())
        #expect(pairs.distance(from: 0, to: 4) == .finite(3))
    }

    @Test func propertiesAgree() {
        #expect(steps.isConnected(using: .bfs()) == steps.isConnected(using: .dfs()))
        #expect(steps.isBipartite(using: .bfs()) == steps.isBipartite(using: .dfs()))
        #expect(steps.isTree(using: .bfs()) == steps.isTree(using: .dfs()))
        #expect(!steps.isCyclic(using: .dfs()))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func componentsAndOrdersAgree() {
            #expect(steps.connectedComponents(using: .dfs()).components == steps.connectedComponents().components)
            #expect(steps.topologicalSort(using: .dfs()).sortedVertices.count == 5)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func pathEnumerationAgrees() {
            #expect(steps.allPaths(from: 0, to: 4, using: .dfs(maxLength: 3)).map(\.vertices) == [[0, 1, 3, 4], [0, 2, 3, 4]])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func augmentingPathSearchesAgree() {
            let pipes = WeightedGraph<Int, Int>(edges: [(0, 1, 3), (0, 2, 2), (1, 3, 2), (2, 3, 2)])
            #expect(pipes.maximumFlow(from: 0, to: 3, using: .fordFulkerson(capacity: .value).augmentingPaths(using: .bfs())).flowValue == 4)
            #expect(pipes.maximumFlow(from: 0, to: 3, using: .fordFulkerson(capacity: .value).augmentingPaths(using: .dfs())).flowValue == 4)
        }
    #endif
}
