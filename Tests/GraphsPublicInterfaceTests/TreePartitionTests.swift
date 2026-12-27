import Graphs
import Testing

struct TreePartitionTests {
    private func check<G: BipartiteGraph & VertexListGraph>(_ graph: G, visible: Set<Int>) where G.VertexDescriptor == Int {
        let order = Array(graph.vertices())
        #expect(Set(order) == visible)
        #expect(Array(graph.leftPartition()) == order.filter { !$0.isMultiple(of: 2) })
        #expect(Array(graph.rightPartition()) == order.filter { $0.isMultiple(of: 2) })
        for vertex in 0 ... 6 {
            let side: BipartitePartition = vertex.isMultiple(of: 2) ? .right : .left
            #expect(graph.partition(of: vertex) == (visible.contains(vertex) ? side : nil))
        }
    }

    @Test func componentsAndSubtreesKeepDeclaredSides() throws {
        let graph = WeightedGraph<Int, Int>(vertices: [0, 1, 2, 3, 4, 5]) {
            (0, 3, 1)
            (3, 2, 1)
            (0, 1, 1)
            (1, 4, 1)
        }
        let known = try #require(graph.bipartiteView { $0.isMultiple(of: 2) ? .right : .left })
        let forest = try #require(known.rootedForest())
        check(forest, visible: [0, 1, 2, 3, 4, 5])
        let tree = try #require(forest.tree(containing: 0))
        check(tree, visible: [0, 1, 2, 3, 4])
        let branch = try #require(tree.subtree(rootedAt: 3))
        check(branch, visible: [2, 3])

        let unrooted = try #require(known.undirected().forest())
        check(unrooted, visible: [0, 1, 2, 3, 4, 5])
        check(try #require(unrooted.tree(containing: 5)), visible: [5])
        check(try #require(unrooted.tree(containing: 1)), visible: [0, 1, 2, 3, 4])

        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            let matching = tree.maximumMatching()
            #expect(matching.unmatchedRightVertices.count == 1)
            #expect(matching.unmatchedLeftVertices.isEmpty)
            #expect(matching.matchingSize == tree.maximumMatching(using: .blossom()).matchingSize)
        #endif
    }

    @Test func aSubtreeReadsOnlyItsOwnSidesAndStopsCallingTheBaseOnCancellation() async throws {
        try await Task {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
            let known = try #require(graph.bipartiteView { $0.isMultiple(of: 2) ? .right : .left })
            var reads: [Int] = []
            var recording = false
            let filtered = known.filterVertices { vertex in
                if recording {
                    reads.append(vertex)
                    if vertex == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                return true
            }
            let checked = try filtered.withTaskCancellation { $0 }
            let tree = try #require(checked.rooted(at: 0))
            let branch = try #require(tree.subtree(rootedAt: 1))
            recording = true
            let right = branch.rightPartition()
            #expect(branch.partition(of: 0) == nil)
            #expect(reads.isEmpty)
            #expect(Array(right).isEmpty)
            #expect(reads == [1, 2])
        }.value
    }

    @Test func spanningSelectionsUseOnlyCoveredVertices() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
        let known = try #require(graph.bipartiteView { $0.isMultiple(of: 2) ? .right : .left })
        let edges = Array(known.outgoingEdges(of: 1))
        let forest = try #require(MinimumSpanningForest(in: known, vertices: [3, 1, 2], edges: edges, totalWeight: 1))
        check(forest, visible: [1, 2, 3])
        let tree = try #require(MinimumSpanningTree(in: known, vertices: [2, 1], edges: edges, totalWeight: 1))
        check(tree, visible: [1, 2])
    }
}
