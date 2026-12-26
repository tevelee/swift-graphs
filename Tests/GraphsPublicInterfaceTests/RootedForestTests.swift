import Graphs
import Testing

struct RootedForestTests {
    @Test func forestsKeepIsolatesAndRejectCycles() throws {
        let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4]) {
            (1, 0, 3)
            (2, 3, 1)
        }
        let directed = try #require(graph.rootedForest())
        #expect(directed.trees.map(\.root) == [1, 2, 4])
        let undirected = try #require(graph.undirected().rootedForest())
        #expect(undirected.trees.map(\.root) == [0, 2, 4])
        #expect(undirected.trees.map(\.vertexCount) == [2, 2, 1])
        #expect(Array(directed.roots()) == [1, 2, 4])
        #expect(directed.heights() == [1: 1, 0: 0, 2: 1, 3: 0, 4: 0])
        #expect(directed.ancestorIndex().lowestCommonAncestor(of: 0, and: 3) == nil)
        #expect(directed.ancestorIndex().lowestCommonAncestor(of: 3, and: 2) == 2)
        #expect(directed.tree(containing: 0)?.root == 1)
        #expect(directed.tree(containing: 8) == nil)
        let cycle = InlineGraph(edges: [(0, 1), (1, 0)])
        #expect(cycle.rootedForest() == nil)
    }

    @Test func rejectsMultipleParentsLoopsAndParallelEdges() throws {
        let empty = WeightedGraph<Int, Int> {}
        #expect(empty.rootedForest()?.trees.isEmpty == true)
        let join = WeightedGraph<Int, Int> {
            (0, 2, 1)
            (1, 2, 1)
        }
        #expect(join.rootedForest() == nil)
        #expect(join.undirected().rootedForest()?.treeCount == 1)
        let parallel = WeightedGraph<Int, Int> {
            (0, 1, 2)
            (0, 1, 1)
        }
        #expect(parallel.undirected().rootedForest() == nil)
        let loop = WeightedGraph<Int, Int> { (0, 0, 1) }
        #expect(loop.rootedForest() == nil)
        #expect(loop.undirected().rootedForest() == nil)
    }

    @Test func allFiveVertexUndirectedGraphsAgainstComponentMerging() throws {
        let ids = Array(0 ..< 5)
        let pairs = ids.flatMap { u in ids.filter { $0 > u }.map { (u, $0) } }
        var accepted = 0
        for mask in 0 ..< 1024 {
            var graph = WeightedGraph<Int, Int>(vertices: ids) {}
            var components = ids
            var acyclic = true
            for (i, (u, v)) in pairs.enumerated() where mask & (1 << i) != 0 {
                graph.addEdge(from: u, to: v, value: i)
                let old = components[v]
                if old == components[u] { acyclic = false }
                for j in ids where components[j] == old { components[j] = components[u] }
            }
            let forest = graph.undirected().rootedForest()
            try #require((forest != nil) == acyclic, "mask \(mask)")
            let undirected = graph.undirected().forest()
            try #require((undirected != nil) == acyclic, "unrooted mask \(mask)")
            guard let forest, let undirected else { continue }
            for tree in undirected.trees {
                for start in tree.vertices() {
                    let reference = try #require(forest.tree(containing: start))
                    for end in tree.vertices() {
                        let path = try #require(tree.path(from: start, to: end))
                        #expect(path.vertices.first == start && path.vertices.last == end)
                        #expect(path.steps.allSatisfy { tree.source(of: $0.edge) == $0.source && tree.destination(of: $0.edge) == $0.destination })
                        #expect(Set(path.vertices).count == path.vertices.count)
                        #expect(reference.contains(vertex: end))
                    }
                }
            }
            accepted += 1
            #expect(forest.treeCount == Set(components).count)
            for tree in forest.trees {
                let members = ids.filter { components[$0] == components[tree.root] }
                #expect(tree.root == members.first)
                #expect(Set(tree.vertices()) == Set(members))
                #expect(tree.edgeCount == members.count - 1)
            }
        }
        #expect(accepted == 291)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func retainedSpanningEdgesKeepDisconnectedTreesAndIsolates() throws {
            let links = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4, 5]) {
                (1, 0, 1)
                (2, 0, 10)
                (1, 2, 2)
                (4, 3, 3)
            }.undirected()
            let selected = links.minimumSpanningForest(weight: .value)
            let forest = try #require(selected.rootedForest())
            #expect(forest.trees.map(\.vertexCount) == [3, 2, 1])
            #expect(forest.parent(of: 1) == 0)
            #expect(forest.parent(of: 2) == 1)
            #expect(forest.isLeaf(5))
            #expect(forest.edges().allSatisfy { selected.contains(edge: $0) })
        }
    #endif
}
