import Graphs
import Testing

/// `.breadthFirst()` and `.depthFirst()` select the same strategies as `.bfs()` and `.dfs()` wherever those are offered.
struct SpelledOutFactoryTests {
    private let steps = InlineGraph<Int, SimpleEdge<Int>>(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4)])

    @Test func searchesVisitInTheSameOrder() {
        #expect(steps.search(from: 0, using: .breadthFirst()).map(\.currentVertex) == steps.search(from: 0, using: .bfs()).map(\.currentVertex))
        #expect(steps.search(from: 0, using: .depthFirst()).map(\.currentVertex) == steps.search(from: 0, using: .dfs()).map(\.currentVertex))
        #expect(
            Array(steps.search(from: 0, using: .depthFirst(order: .postorder))) == Array(steps.search(from: 0, using: .dfs(order: .postorder)))
        )
    }

    @Test func traversalsCollectTheSameVertices() {
        #expect(steps.traverse(from: 0, using: .breadthFirst()).vertices == steps.traverse(from: 0, using: .bfs()).vertices)
        #expect(steps.traverse(from: 0, using: .depthFirst()).vertices == steps.traverse(from: 0, using: .dfs()).vertices)
        #expect(
            steps.traverse(from: 0, using: .depthFirst(order: .postorder)).vertices == steps.traverse(from: 0, using: .dfs(order: .postorder)).vertices
        )
    }

    @Test func routesAndDistancesAgree() {
        #expect(steps.shortestPath(from: 0, to: 4, using: .breadthFirst()) == steps.shortestPath(from: 0, to: 4, using: .bfs()))
        #expect(steps.shortestDistance(from: 0, to: 4, using: .breadthFirst()) == 3)
        #expect(steps.shortestDistances(from: 0, using: .breadthFirst())[4] == steps.shortestDistances(from: 0, using: .bfs())[4])
        #expect(steps.shortestPaths(from: 0, using: .breadthFirst()).distance(to: 4) == steps.shortestPaths(from: 0, using: .bfs()).distance(to: 4))
        #expect(steps.shortestPathCount(from: 0, to: 4, using: .breadthFirst()) == 2)
        #expect(steps.allShortestPaths(from: 0, to: 4, using: .breadthFirst().recordingAllPredecessors()).count == 2)
        let pairs = steps.shortestPathsForAllPairs(using: .breadthFirst().allPairs())
        #expect(pairs.distance(from: 0, to: 4) == .finite(3))
    }

    @Test func propertiesAgree() {
        #expect(steps.isConnected(using: .breadthFirst()) == steps.isConnected(using: .bfs()))
        #expect(steps.isConnected(using: .depthFirst()) == steps.isConnected(using: .dfs()))
        #expect(steps.isBipartite(using: .breadthFirst()) == steps.isBipartite(using: .bfs()))
        #expect(steps.isBipartite(using: .depthFirst()) == steps.isBipartite(using: .dfs()))
        #expect(steps.isTree(using: .breadthFirst()) == steps.isTree(using: .bfs()))
        #expect(steps.isTree(using: .depthFirst()) == steps.isTree(using: .dfs()))
        #expect(steps.isCyclic(using: .depthFirst()) == steps.isCyclic(using: .dfs()))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func componentsAndOrdersAgree() {
            #expect(steps.connectedComponents(using: .depthFirst()).components == steps.connectedComponents(using: .dfs()).components)
            #expect(steps.topologicalSort(using: .depthFirst()).sortedVertices == steps.topologicalSort(using: .dfs()).sortedVertices)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func pathEnumerationAgrees() {
            #expect(steps.allPaths(from: 0, to: 4, using: .depthFirst(maxLength: 3)).map(\.vertices) == [[0, 1, 3, 4], [0, 2, 3, 4]])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func augmentingPathSearchesAgree() {
            let pipes = WeightedGraph<Int, Int>(edges: [(0, 1, 3), (0, 2, 2), (1, 3, 2), (2, 3, 2)])
            #expect(pipes.flow(from: 0, to: 3).maximum(using: .fordFulkerson(capacity: .value).augmentingPaths(using: .breadthFirst())).flowValue == 4)
            #expect(pipes.flow(from: 0, to: 3).maximum(using: .fordFulkerson(capacity: .value).augmentingPaths(using: .depthFirst())).flowValue == 4)
        }
    #endif
}
