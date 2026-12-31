import Graphs
import Testing

struct SearchTreeTests {
    @Test func searchesChooseTheirOwnParents() throws {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (3, 2), (2, 4), (4, 0)])
        let bfs = try #require(graph.searchTree(from: 0, using: .bfs()))
        let dfs = try #require(graph.searchTree(from: 0, using: .dfs()))
        let defaultTree = try #require(graph.searchTree(from: 0))
        #expect(defaultTree.parent(of: 2) == 3)
        #expect(bfs.parent(of: 2) == 0)
        #expect(dfs.parent(of: 2) == 3)
        #expect(Array(bfs.vertices()) == [0, 1, 3, 2, 4])
        #expect(Array(dfs.vertices()) == [0, 1, 3, 2, 4])
        #expect(bfs.subtree(rootedAt: 1)?.vertexCount == 2)
        #expect(dfs.subtree(rootedAt: 1)?.vertexCount == 4)
    }

    @Test func aBoundedSearchKeepsItsFrontierWithoutReadingIt() throws {
        var rows: [Int] = []
        let implicit = LazyIncidenceGraph { (v: Int) in
            rows.append(v)
            return [2 * v, 2 * v + 1]
        }
        var events: [Int] = []
        let tree = try #require(
            implicit.searchTree(
                from: 1,
                using: .bfs().stoppingAfterExpanding(2).observing(.vertexDiscovered) { events.append($0) }
            )
        )
        #expect(events == [1, 2, 3, 4, 5])
        #expect(rows == [1, 2])
        #expect(Array(tree.vertices()) == [1, 2, 4, 5, 3])
        #expect(tree.parent(of: 5) == 2)
        #expect(tree.isLeaf(3))
        #expect(implicit.searchTree(from: 1, using: .bfs().stoppingAfterExpanding(0)) == nil)
        #expect(implicit.searchTree(from: 1, using: .dfs().stoppingAfterDiscovering(0)) == nil)
        #expect(rows == [1, 2])
    }

    @Test func reopeningReplacesAnEarlierParentAndClosesSubtreeRanges() throws {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3), (3, 4)])
        var events: [Int] = []
        let tree = try #require(
            graph.searchTree(
                from: 0,
                using: .dfs().withinDepth(2, revisiting: .whenShallower).observing(.vertexDiscovered) { events.append($0) }
            )
        )
        #expect(events == [0, 1, 2, 2, 3])
        #expect(tree.subtree(rootedAt: 1)?.vertexCount == 1)
        #expect(tree.subtree(rootedAt: 2)?.vertexCount == 2)
        #expect(tree.parent(of: 2) == 0)
        #expect(tree.depth(of: 3) == 2)
        #expect(tree.depth(of: 4) == nil)
    }

    @Test func policiesInspectTheOriginalContextAndKeepOnlyTheAcceptedParallelEdge() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 7)
            (0, 1, 3)
            (1, 2, 1)
        }
        let rejected = try #require(graph.outgoingEdges(of: 0).first { graph[$0] == 7 })
        let bfs = try #require(graph.searchTree(from: 0, using: .bfs().allowingTraversal { step in graph[step.via] != 7 }))
        let dfs = try #require(
            graph.searchTree(
                from: 0,
                using: .dfs().allowingTraversal { step in
                    graph[step.via] != 7 && step.context.depth() == 0
                }
            )
        )
        #expect(bfs.vertexCount == 3)
        #expect(dfs.vertexCount == 2)
        for tree in [bfs, dfs] {
            let accepted = try #require(tree.edge(from: 0, to: 1))
            #expect(tree[accepted] == 3)
            #expect(tree.source(of: rejected) == nil)
            #expect(tree.destination(of: rejected) == nil)
        }
    }

    @Test func cancellationStopsBothSearches() async {
        for breadthFirst in [true, false] {
            let task = Task {
                var rows = 0
                let graph = LazyIncidenceGraph { (v: Int) in
                    rows += 1
                    if rows == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                    return v < 100 ? [v + 1] : []
                }
                do {
                    _ = try graph.withTaskCancellation { view in
                        breadthFirst ? view.searchTree(from: 0, using: .bfs()) : view.searchTree(from: 0, using: .dfs())
                    }
                    return false
                } catch is CancellationError {
                    return rows == 3
                } catch {
                    return false
                }
            }
            #expect(await task.value)
        }
    }

    @Test func allFourVertexDirectedGraphsAgainstIndependentDistances() throws {
        let ids = Array(0 ..< 4)
        let arcs = ids.flatMap { u in ids.filter { $0 != u }.map { (u, $0) } }
        for mask in 0 ..< 4096 {
            var graph = WeightedGraph<Int, Int>(vertices: ids) {}
            var costs = ids.map { u in ids.map { v in u == v ? 0 : 100 } }
            for (i, (u, v)) in arcs.enumerated() where mask & (1 << i) != 0 {
                graph.addEdge(from: u, to: v, value: i)
                costs[u][v] = 1
            }
            for k in ids {
                for u in ids {
                    for v in ids {
                        let via = costs[u][k] + costs[k][v]
                        costs[u][v] = min(costs[u][v], via)
                    }
                }
            }
            for source in ids {
                let bfs = try #require(graph.searchTree(from: source, using: .bfs()))
                let dfs = try #require(graph.searchTree(from: source, using: .dfs()))
                let wanted = ids.filter { costs[source][$0] < 100 }
                let valid =
                    bfs.vertexCount == wanted.count && dfs.vertexCount == wanted.count
                    && wanted.allSatisfy { v in
                        bfs.depth(of: v) == costs[source][v] && dfs.contains(vertex: v)
                    }
                try #require(valid, "mask \(mask), source \(source)")
            }
        }
    }
}
