import Graphs
import Testing

struct RootedTreeTests {
    @Test func rootingRequiresOneWholeTreeWithASuitableRoot() throws {
        let empty = WeightedGraph<Int, Int>()
        #expect(empty.rooted(at: 0) == nil)
        let chain = InlineGraph(edges: [(0, 1), (1, 2)])
        let tree = try #require(chain.rooted(at: 0))
        #expect(Array(tree.vertices()) == [0, 1, 2])
        #expect(chain.rooted(at: 1) == nil)
        #expect(chain.rooted(at: 42) == nil)
        #expect(InlineGraph(edges: [(0, 1), (2, 1)]).rooted(at: 0) == nil)
        #expect(InlineGraph(edges: [(0, 1), (0, 2), (1, 2)]).rooted(at: 0) == nil)
        let parallel = WeightedGraph<Int, Int>(vertices: [2]) {
            (0, 1, 1)
            (0, 1, 2)
        }
        #expect(parallel.undirected().rooted(at: 0) == nil)
        let loop = WeightedGraph<Int, Int>(vertices: [1]) { (0, 0, 1) }
        #expect(loop.undirected().rooted(at: 0) == nil)
        let single = WeightedGraph<Int, Int>(vertices: [1]) {}
        let root = try #require(single.undirected().rooted(at: 1))
        #expect(root.edgeCount == 0)
        #expect(root.edges().isEmpty)
        #expect(root.parent(of: 1) == nil)
    }

    @Test func leafPredicateCanBePassedDirectlyToFilter() throws {
        func leaves<G: RootedForest & BidirectionalGraph & VertexListGraph>(in forest: G) -> [G.VertexDescriptor] {
            let isLeaf = forest.isLeaf
            return forest.vertices().filter(isLeaf)
        }

        let chain = InlineGraph(edges: [(0, 1), (1, 2)])
        let tree = try #require(chain.rooted(at: 0))
        #expect(tree.vertices().filter(tree.isLeaf) == [2])
        #expect(leaves(in: tree) == [2])
        #expect(leaves(in: tree.filterVertices { $0 != 1 }) == [0, 2])

        let unrooted = chain.indexingIncomingEdges()
        #expect(unrooted.vertices().filter(unrooted.isLeaf) == [0, 2])
    }

    @Test func bothSpellingsOfLeafAgreeInARootedTree() throws {
        // Generic code cannot see that the graph has a root.
        func leaves<G: BidirectionalGraph & VertexListGraph>(of graph: G) -> [Int] where G.VertexDescriptor == Int {
            graph.vertices().filter { graph.isLeaf(vertex: $0) }
        }
        let chain = InlineGraph(edges: [(0, 1), (1, 2)])
        let tree = try #require(chain.rooted(at: 0))
        #expect(!tree.isLeaf(0) && !tree.isLeaf(vertex: 0))
        #expect(leaves(of: tree) == [2])
        #expect(leaves(of: tree.memoized()) == [2])
        #expect(leaves(of: tree.filterVertices { $0 != 2 }) == [1])
        let tip = try #require(tree.subtree(rootedAt: 2))
        #expect(tip.isLeaf(2) && tip.isLeaf(vertex: 2))
        #expect(leaves(of: tip) == [2])

        // Without a root, both ends of the chain have one edge.
        #expect(leaves(of: tree.undirected()) == [0, 2])
        #expect(leaves(of: chain.indexingIncomingEdges()) == [0, 2])
    }

    @Test func subtreeSharesDescriptorsButResetsDepthAndParent() throws {
        let chain = WeightedGraph<Int, Int> {
            (0, 1, 3)
            (1, 2, 5)
            (2, 3, 7)
        }
        let tree = try #require(chain.rooted(at: 0))
        let branch = try #require(tree.subtree(rootedAt: 1))
        #expect(branch.parent(of: 1) == nil)
        #expect(branch.depth(of: 2) == 1)
        #expect(branch.depth(of: 0) == nil)
        #expect(branch.inDegree(of: 1) == 0)
        #expect(branch.outDegree(of: 0) == 0)
        #expect(branch.subtree(rootedAt: 0) == nil)
        #expect(!branch.isAncestor(0, of: 1))
        #expect(!branch.isAncestor(1, of: 1))
        #expect(branch.edges().map { branch[$0] } == [5, 7])
        #expect(branch.isAncestor(1, of: 3))
        let hidden = try #require(tree.outgoingEdges(of: 0).first)
        #expect(branch.destination(of: hidden) == nil)
        #expect(branch.source(of: hidden) == nil)
        let tip = try #require(branch.subtree(rootedAt: 3))
        #expect(tip.isLeaf(3))
        #expect(tip.edgeCount == 0)
        #expect(tip.depth(of: 3) == 0)
        #expect(Array(branch.reversed().topologicalOrder) == [3, 2, 1])
        let cost = branch.costFromBase(.value)
        let edge = try #require(branch.edges().first)
        #expect(cost.costToExplore(edge, branch) == 5)
    }

    private enum Fee: EdgeProperty { static let defaultValue = 0 }
    private enum Count: VertexProperty { static let defaultValue = 0 }

    @Test func propertiesAndEdgeLookupRespectTheSubtreeBoundary() throws {
        var graph = AdjacencyList()
        let root = graph.addVertex()
        let tip = graph.addVertex()
        graph[tip][Count.self] = 2
        let inserted = graph.addEdge(from: root, to: tip) { $0[Fee.self] = 7 }
        let edge = try #require(inserted)
        let tree = try #require(graph.rooted(at: root))
        #expect(tree[tip][Count.self] == 2)
        #expect(tree[edge][Fee.self] == 7)
        #expect(tree.edge(from: root, to: tip) == edge)
        #expect(tree.edge(from: tip, to: root) == nil)
        #expect(tree.subtree(rootedAt: tip)?.edge(from: root, to: tip) == nil)
    }

    @Test func oppositeIncidenceRetainsTheOriginalPayload() throws {
        let graph = WeightedGraph<Int, Int> { (0, 1, 5) }.undirected()
        let tree = try #require(graph.rooted(at: 1))
        let edge = try #require(tree.outgoingEdges(of: 1).first)
        let opposite = try #require(Array(graph.outgoingEdges(of: 0)).first)
        #expect(tree.source(of: edge) == 1)
        #expect(tree.destination(of: edge) == 0)
        #expect(tree.source(of: opposite) == nil)
        #expect(tree.destination(of: opposite) == nil)
        #expect(tree[edge] == 5)
        #expect(tree.parent(of: 0) == 1)
        #expect(Array(tree.incomingEdges(of: 0)) == [edge])
    }

    @Test func boundedIndexNeverGeneratesTheBoundaryRows() throws {
        var rows: [Int] = []
        let lazy = LazyTree(root: 1) { n in
            rows.append(n)
            return [2 * n, 2 * n + 1]
        }
        let root = lazy.indexed(throughDepth: 0)
        #expect(root.vertexCount == 1 && root.isLeaf(root.root))
        #expect(rows.isEmpty)
        let tree = lazy.indexed(throughDepth: 3)
        #expect(tree.vertexCount == 15)
        #expect(tree.topologicalOrder.first == 1 && tree.parent(of: 14) == 7)
        #expect(tree.isLeaf(8))
        let branch = try #require(tree.subtree(rootedAt: 3))
        #expect(branch.vertexCount == 7)
        #expect(rows.sorted() == Array(1 ... 7))
        #expect(!lazy.isLeaf(8))
        let chain = LazyTree(root: 0) { i in i < 4 ? [i + 1] : [] }
        #expect(Array(chain.indexed().vertices()) == Array(0 ... 4))
    }

    @Test func cancelledLazyIndexStopsAndThrows() async {
        let task = Task {
            var rows = 0
            let lazy = LazyTree(root: 0) { i in
                rows += 1
                if rows == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                return i < 50 ? [i + 1] : []
            }
            do {
                _ = try lazy.withTaskCancellation { $0.indexed().vertexCount }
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
