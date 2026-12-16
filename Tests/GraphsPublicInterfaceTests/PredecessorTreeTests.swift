import Graphs
import Testing

struct PredecessorTreeTests {
    @Test func savedRoutesKeepOriginalEdges() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
        let paths = graph.shortestPaths(from: 0, using: .bfs())
        let tree: IndexedRootedTree<InlineGraph<Int, SimpleEdge<Int>>> = try #require(paths.bound(to: graph).predecessorTree())
        #expect(Array(tree.edges()) == paths.path(to: 2, in: graph)?.edges)
    }

    @Test func incompleteOrInvalidRowsDoNotProduceTrees() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 1)])
        let capped = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(1))
        #expect(capped.bound(to: graph).predecessorTree() == nil)
        let cycle = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0), 1: .finite(1), 2: .finite(2)],
            predecessors: [1: SimpleEdge(source: 2, destination: 1), 2: SimpleEdge(source: 1, destination: 2)],
            hasNegativeCycle: false
        )
        #expect(cycle.bound(to: graph).predecessorTree() == nil)
        let negative = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
            source: 0,
            distances: [0: .finite(0)],
            predecessors: [:],
            hasNegativeCycle: true
        )
        #expect(negative.bound(to: graph).predecessorTree() == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func dijkstraKeepsOnlyFinalEdgesAndPreservesCosts() throws {
            let graph = WeightedGraph<String, UInt>(vertices: ["island"]) {
                ("S", "T", 10)
                ("S", "A", 2)
                ("A", "T", 7)
                ("A", "T", 1)
            }
            let saved = graph.shortestPaths(from: "S", using: .dijkstra(weight: .value)).bound(to: graph)
            let tree = try #require(saved.predecessorTree())
            #expect(tree.parent(of: "T") == "A")
            #expect(tree.depth(of: "T") == 2)
            #expect(saved.distance(to: "T") == .finite(3))
            #expect(tree.depth(of: "island") == nil)
            #expect(Array(tree.edges()) == saved.path(to: "T")?.edges)
            #expect(tree.edges().map { tree[$0] } == [2, 1])
            let rejected = try #require(graph.outgoingEdges(of: "A").first { graph[$0] == 7 })
            #expect(tree.source(of: rejected) == nil)
        }
    #endif

    @Test func indexingSavedPathsNeverExpandsAnotherVertex() throws {
        var reads = 0
        let graph = LazyIncidenceGraph { (v: Int) in
            reads += 1
            return v < 4 ? [v + 1] : []
        }.withVertices(0 ... 5)
        let saved = graph.shortestPaths(from: 0, using: .bfs()).bound(to: graph)
        let before = reads
        let tree = try #require(saved.predecessorTree())
        #expect(tree.vertexCount == 5)
        #expect(tree.subtree(rootedAt: 1)?.vertexCount == 4)
        #expect(tree.parent(of: 4) == 3)
        #expect(reads == before)
    }
}
