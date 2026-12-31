import Graphs
import Testing

struct TreePathIndexTests {
    @Test func aPathToTheSameVertexHasNoEdgesEvenAfterAnInfinitePrefix() throws {
        let graph = WeightedGraph<Int, Double>(edges: [(0, 1, .infinity), (1, 2, 1)])
        let tree = try #require(graph.rootedForest())
        let index = tree.pathSumIndex(using: graph.edgeMap { graph[$0] })

        #expect(index.sum(from: 0, to: 1) == .infinity)
        #expect(index.sum(from: 1, to: 1) == 0)
        #expect(index.sum(from: 2, to: 2) == 0)
        #expect(index.sum(from: 3, to: 3) == nil)
    }

    @Test func branchSumsExcludeTheSharedPrefix() throws {
        let graph = WeightedGraph<Int, Int>(vertices: [9]) {
            (0, 1, 100)
            (1, 2, -7)
            (1, 3, 5)
            (3, 4, 9)
        }
        let forest = try #require(graph.rootedForest())
        var reads = 0
        let lengths = graph.edgeMap { edge -> Int in
            reads += 1
            return graph[edge]
        }
        let index = forest.pathSumIndex(using: lengths)
        #expect(index.sum(from: 2, to: 4) == 7)
        #expect(index.sum(from: 4, to: 2) == 7)
        #expect(index.sum(from: 0, to: 2) == 93)
        #expect(index.sum(from: 9, to: 9) == 0)
        #expect(index.sum(from: 9, to: 1) == nil)
        #expect(index.sum(from: 10, to: 10) == nil)
        #expect(reads == graph.edgeCount)
        let ancestors = forest.ancestorIndex()
        #expect(ancestors.vertex(at: 0, from: 9, to: 1) == nil)
        #expect(ancestors.vertex(at: 0, from: 10, to: 10) == nil)
        #expect(ancestors.vertex(at: Int.max, from: 1, to: 2) == nil)
        #expect(ancestors.vertex(at: -1, from: 1, to: 2) == nil)
    }

    @Test func everyStepAndSumMatchesAnExplicitPath() throws {
        func children(of vertex: Int) -> [Int] {
            [2 * vertex, 2 * vertex + 1].filter { $0 <= 31 }
        }
        let graph = LazyIncidenceGraph(neighbors: children).withVertices(1 ... 31).indexingIncomingEdges().undirected()
        let rooted = LazyTree(root: 1, children: children).indexed()
        let sums = rooted.pathSumIndex(using: rooted.edgeMap { UInt($0.destination) })
        let ancestors = sums.ancestors
        for source in rooted.vertices() {
            for target in rooted.vertices() {
                let path = try #require(graph.shortestPath(from: source, to: target))
                let expected = zip(path.vertices, path.vertices.dropFirst()).reduce(UInt.zero) { $0 + UInt(max($1.0, $1.1)) }
                #expect(sums.sum(from: source, to: target) == expected)
                let steps = path.vertices.indices.compactMap { ancestors.vertex(at: $0, from: source, to: target) }
                #expect(steps == path.vertices)
                #expect(ancestors.vertex(at: path.vertices.count, from: source, to: target) == nil)
            }
        }
    }
}
