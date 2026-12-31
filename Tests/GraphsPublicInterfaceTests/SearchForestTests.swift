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

    @Test func defaultForestUsesHopsAndReadsSinglePassSourcesOnce() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (3, 2, 20)
        }
        let starts = AnyIterator([0, 3, 0].makeIterator())
        let forest = try #require(graph.searchForest(fromAnyOf: starts))
        #expect(forest.trees.map(\.root) == [0, 3])
        #expect(forest.parent(of: 2) == 3)
        #expect(graph.searchForest(fromAnyOf: [])?.treeCount == 0)
    }

    @Test func nearestOriginsAgreeWithAllPairsDistancesOnEveryFourVertexDigraph() throws {
        let ids = Array(0 ..< 4)
        let pairs = ids.flatMap { u in ids.filter { $0 != u }.map { (u, $0) } }
        for mask in 0 ..< (1 << pairs.count) {
            var distances = Array(repeating: Array(repeating: 4, count: 4), count: 4)
            var graph = InlineGraph<Int, SimpleEdge<Int>>()
            for u in ids {
                distances[u][u] = 0
                graph.addVertex(u)
            }
            for (i, pair) in pairs.enumerated() where mask & (1 << i) != 0 {
                distances[pair.0][pair.1] = 1
                graph.addEdge(from: pair.0, to: pair.1)
            }
            for k in ids {
                for u in ids {
                    for v in ids {
                        distances[u][v] = min(distances[u][v], distances[u][k] + distances[k][v])
                    }
                }
            }

            let forest = try #require(graph.searchForest(fromAnyOf: [1, 0], using: .bfs()))
            for vertex in ids {
                let root = distances[1][vertex] <= distances[0][vertex] ? 1 : 0
                let hops = distances[root][vertex]
                let tree = forest.tree(containing: vertex)
                #expect(tree?.root == (hops == 4 ? nil : root), "mask \(mask) at \(vertex)")
                #expect(tree?.depth(of: vertex) == (hops == 4 ? nil : hops), "mask \(mask) at \(vertex)")
            }
        }
    }

    @Test func conflictingWinningPathsCannotShareOneParent() {
        let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3)])
        let policy = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal {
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
