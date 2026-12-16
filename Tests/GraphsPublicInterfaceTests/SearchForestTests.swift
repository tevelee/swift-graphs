import Graphs
import Testing

struct SearchForestTests {
    @Test func oneSearchKeepsTiesIsolatesAndBudgets() throws {
        let graph = InlineGraph(vertices: [0, 1, 2, 3, 4, 5]) { [[2], [2], [3], [], [], []][$0] }
        var seen: [Int] = []
        let forest = try #require(graph.searchForest(fromAnyOf: [1, 0, 1, 4], using: .bfs().observing(.vertexDiscovered) { seen.append($0) }))
        #expect(seen == [1, 0, 4, 2, 3])
        #expect(forest.trees.map(\.root) == [1, 0, 4])
        #expect(forest.tree(containing: 3)?.root == 1)
        #expect(forest.tree(containing: 5) == nil)
        #expect(forest.parent(of: 2) == 1)
        #expect(forest.heights() == [1: 2, 0: 0, 4: 0, 2: 1, 3: 0])
        #expect(graph.searchForest(fromAnyOf: [], using: .bfs())?.treeCount == 0)
        let limited = try #require(graph.searchForest(fromAnyOf: [0, 1], using: .bfs().stoppingAfterExpanding(1)))
        #expect(Array(limited.vertices()) == [0])
    }

    @Test func conflictingWinningPathsCannotShareOneParent() {
        let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3)])
        let policy = BFSSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal {
            $0.to != 3 || $0.context.origin == 1
        }
        #expect(graph.searchForest(fromAnyOf: [0, 1], using: policy) == nil)
        #expect(graph.searchForest(fromAnyOf: [1, 0], using: policy)?.parent(of: 3) == 2)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedForestKeepsFinalLabelsAndParallelEdgeIdentity() throws {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 9)
                (3, 2, 1)
                (2, 1, 8)
                (2, 1, 0)
                (1, 4, 1)
            }
            let forest = try #require(graph.searchForest(fromAnyOf: [0, 3], using: .dijkstra(weight: .value)))
            let tree = try #require(forest.tree(containing: 4))
            #expect(tree.path(to: 4)?.vertices == [3, 2, 1, 4])
            let edge = try #require(forest.parentEdge(of: 1))
            #expect(graph[edge] == 0)
            let rejected = try #require(graph.outgoingEdges(of: 2).first { graph[$0] == 8 })
            #expect(forest.source(of: rejected) == nil && forest.destination(of: rejected) == nil)
            #expect(graph.searchForest(fromAnyOf: [0, 3], using: .dijkstra(weight: .value).withinCost(1))?.vertexCount == 4)
        }
    #endif
}
