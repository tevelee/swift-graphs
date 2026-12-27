import Graphs
import Testing

struct BinaryTreeTests {
    private struct Slots: BinaryIncidenceGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let rows: [(Int?, Int?)]

        func vertices() -> Range<Int> { rows.indices }
        func edges() -> [Int] { vertices().flatMap(outgoingEdges) }
        func leftEdge(of v: Int) -> Int? { rows[v].0.map { _ in 2 * v } }
        func rightEdge(of v: Int) -> Int? { rows[v].1.map { _ in 2 * v + 1 } }
        func outgoingEdges(of v: Int) -> [Int] { [leftEdge(of: v), rightEdge(of: v)].compactMap { $0 } }
        func source(of edge: Int) -> Int? { edge / 2 }
        func destination(of edge: Int) -> Int? { edge.isMultiple(of: 2) ? rows[edge / 2].0 : rows[edge / 2].1 }
    }

    private final class SinglePassSlots: BinaryIncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let graph: Slots
        var opened: [Int] = []

        init(_ rows: [(Int?, Int?)]) { graph = Slots(rows: rows) }

        func binaryEdges(of vertex: Int) -> (left: Int?, right: Int?) {
            defer { opened.append(vertex) }
            return opened.contains(vertex) ? (nil, nil) : graph.binaryEdges(of: vertex)
        }

        func leftEdge(of vertex: Int) -> Int? { binaryEdges(of: vertex).left }
        func rightEdge(of vertex: Int) -> Int? { binaryEdges(of: vertex).right }
        func outgoingEdges(of vertex: Int) -> [Int] {
            let pair = binaryEdges(of: vertex)
            return [pair.right, pair.left].compactMap { $0 }
        }
        func source(of edge: Int) -> Int? { graph.source(of: edge) }
        func destination(of edge: Int) -> Int? { graph.destination(of: edge) }
    }

    @Test func inorderReplaysBothPositionsAcrossRoots() {
        let graph = SinglePassSlots([(1, nil), (2, 3), (nil, nil), (nil, nil)])
        var examined: [Int] = []
        let strategy = OrderedDepthFirstSearch<SinglePassSlots>(order: .inorder)
            .withinDepth(1)
            .observing(.edgeExamined) { examined.append($0) }
        let reached = graph.reachableVertices(fromAnyOf: [0, 1, 2], using: strategy)
        #expect(reached == [0, 1, 2, 3])
        #expect(graph.opened == [0, 1, 2, 3])
        #expect(examined == [0, 2, 3, 2, 3])
    }

    @Test func inorderReplaysARightOnlyChildWhenReopening() {
        // Reach 2 first at the depth limit, then by the shorter right branch.
        let graph = SinglePassSlots([(1, 2), (2, nil), (nil, 3), (nil, nil)])
        let order = OrderedDepthFirstSearch<SinglePassSlots>(order: .inorder)
            .withinDepth(2, revisiting: .whenShallower)
        #expect(Array(graph.search(from: 0, using: order)) == [2, 1, 0, 3])
        #expect(graph.opened == [0, 1, 2, 3])
    }

    @Test func sharedLeftChildAndBackEdgeDoNotHideParents() {
        let graph = Slots(rows: [(1, 2), (nil, 3), (3, nil), (nil, nil)])
        #expect(graph.rooted(at: 0) == nil)
        #expect(graph.traverse(from: 0, using: .dfs(order: .inorder)).vertices == [1, 3, 0, 2])
        let cyclic = Slots(rows: [(0, 1), (0, nil)])
        #expect(Array(cyclic.search(from: 0, using: .dfs(order: .inorder))) == [0, 1])
    }

    @Test func prunedLeftBranchAndBudgetStillEmitTheParent() {
        let graph = Slots(rows: [(1, 2), (nil, nil), (nil, nil)])
        let order = OrderedDepthFirstSearch<Slots>(order: .inorder)
        #expect(Array(graph.search(from: 0, using: order.allowingTraversal { $0.to != 1 })) == [0, 2])
        #expect(Array(graph.search(from: 0, using: order.stoppingAfterDiscovering(1))) == [0])
    }

    @Test func everyThreeVertexGraphAgreesWithRecursiveInorder() {
        // Each of six positions is vacant or points to one of three vertices.
        for encoding in 0 ..< 4096 {
            var digits = encoding
            func next() -> Int? {
                defer { digits /= 4 }
                return digits % 4 == 3 ? nil : digits % 4
            }
            let graph = Slots(rows: (0 ..< 3).map { _ in (next(), next()) })
            var visited: Set<Int> = []
            var expected: [Int] = []
            func visit(_ vertex: Int) {
                guard visited.insert(vertex).inserted else { return }
                if let left = graph.rows[vertex].0 { visit(left) }
                expected.append(vertex)
                if let right = graph.rows[vertex].1 { visit(right) }
            }
            visit(0)
            let result = graph.traverse(from: 0, using: .dfs(order: .inorder))
            #expect(result.vertices == expected, "Slot encoding \(encoding)")
        }
    }

    @Test func positionsSurviveIndexingSubtreesAndCuts() throws {
        func checkForest<F: BinaryForest>(_ forest: F) where F.VertexDescriptor == Int {
            #expect(forest.leftNeighbor(of: 0) == nil)
            #expect(forest.rightNeighbor(of: 0) == 2)
        }
        func checkTree<T: BinaryTree>(_ tree: T) where T.VertexDescriptor == Int {
            #expect(tree.leftNeighbor(of: tree.root) == 1)
            #expect(tree.rightNeighbor(of: tree.root) == 2)
        }

        let graph = Slots(rows: [(1, 2), (nil, 3), (nil, nil), (nil, nil)])
        let tree = try #require(graph.rooted(at: 0))
        checkTree(tree.memoized())
        let prefix = tree.indexed(throughDepth: 1)
        #expect(prefix.rightEdge(of: 1) == nil)
        let branch = try #require(tree.subtree(rootedAt: 1))
        #expect(branch.leftEdge(of: 0) == nil)
        #expect(branch.rightNeighbor(of: 1) == 3)
        let cut = tree.filterEdges { $0 != 0 }
        checkForest(cut)
        checkForest(tree.induced(by: [0, 2]))
        checkForest(tree.retainingEdges([1]))
        checkForest(try #require(cut.rootedForest()))
        let reversed = tree.orderingOutgoingEdges(by: >)
        #expect(Array(reversed.children(of: 0)) == [2, 1])
        #expect(reversed.traverse(from: 0, using: .dfs(order: .inorder)).vertices == [1, 3, 0, 2])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func settlementOrderAndParallelEdgesPreservePositions() throws {
            let graph = Slots(rows: [(1, 2), (nil, 3), (nil, nil), (nil, nil)])
            let weight = CostDefinition<Slots, UInt>.edge { $0 == 0 ? 8 : 1 }
            let tree = try #require(graph.searchTree(from: 0, using: .dijkstra(weight: weight)))
            #expect(Array(tree.children(of: 0)) == [2, 1])
            #expect(tree.traverse(from: 0, using: .dfs(order: .inorder)).vertices == [1, 3, 0, 2])
            let parallel = Slots(rows: [(1, 1), (nil, nil)])
            let selected = try #require(parallel.searchTree(from: 0, using: .dijkstra(weight: weight)))
            #expect(selected.leftEdge(of: 0) == nil)
            #expect(selected.rightEdge(of: 0) == 1)
            #expect(selected.position(of: 0) == nil)
            #expect(selected.position(of: 1) == .right)
            #expect(selected.positions(to: 1) == [.right])
            #expect(Array(selected.search(from: 0, using: .dfs(order: .inorder))) == [0, 1])
        }
    #endif
}
