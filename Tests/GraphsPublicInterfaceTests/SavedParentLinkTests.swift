import Graphs
import Testing

struct SavedParentLinkTests {
    private final class Network: IncidenceGraph, VertexListGraph, EdgeListGraph {
        let links = [(0, 1), (0, 4), (1, 2), (1, 3), (2, 5), (7, 8)]
        var reads = 0

        func vertices() -> Range<Int> { 0 ..< 9 }
        func edges() -> Range<Int> { links.indices }
        func outgoingEdges(of vertex: Int) -> [Int] { links.indices.filter { links[$0].0 == vertex } }
        func source(of edge: Int) -> Int? {
            reads += 1
            return links[edge].0
        }

        func destination(of edge: Int) -> Int? {
            reads += 1
            return links[edge].1
        }
    }

    @Test func tablesUseSavedLinksThroughAGenericCaller() throws {
        let network = Network()
        let forest = try #require(network.rootedForest())
        let tree = try #require(forest.tree(containing: 1))
        let branch = try #require(tree.subtree(rootedAt: 1))

        func check<T: RootedForest<Int, Int> & TopologicallyOrderedGraph>(_ input: T, edges: [Int]) {
            network.reads = 0
            let ancestry = input.ancestorIndex()
            #expect(ancestry.lowestCommonAncestor(of: 5, and: 3) == 1)
            #expect(ancestry.distance(from: 5, to: 3) == 3)
            #expect(network.reads == 0)
            var visited: [Int] = []
            let sums = input.pathSumIndex(
                using: input.edgeMap { edge in
                    visited.append(edge)
                    return edge + 1
                }
            )
            #expect(sums.sum(from: 5, to: 3) == 12)
            #expect(visited == edges)
            #expect(network.reads == 0)
        }

        check(forest, edges: [0, 1, 2, 3, 4, 5])
        check(tree, edges: [0, 1, 2, 3, 4])
        check(branch, edges: [2, 3, 4])
        #expect(branch.ancestorIndex().parent(of: 1) == nil)
        #expect(forest.ancestorIndex().parent(of: 8) == 7)
        #expect(forest.ancestorIndex().distance(from: 5, to: 6) == nil)
    }

    @Test func cancellationInThePropertyMapStopsTheScan() async {
        await Task {
            let input = Network()
            var reads = 0
            #expect(throws: CancellationError.self) {
                try input.withTaskCancellation { graph in
                    let forest = try #require(graph.rootedForest())
                    let sums = forest.pathSumIndex(
                        using: forest.edgeMap { _ in
                            reads += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                            return 1
                        }
                    )
                    #expect(sums.sum(from: 1, to: 2) == nil)
                }
            }
            #expect(reads == 1)
        }.value
    }

    @Test func cancellingWhileIndexingStopsVertexHashes() async throws {
        final class Probe {
            var remaining: Int?
            var lateHashes = 0
        }

        struct Vertex: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                if let remaining = probe.remaining {
                    if Task.isCancelled {
                        probe.lateHashes += 1
                    } else {
                        probe.remaining = remaining - 1
                        if remaining == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
                hasher.combine(id)
            }
        }

        // Include insertions that would resize a growing dictionary.
        for stop in 1 ... 65 {
            try await Task {
                let probe = Probe()
                let vertices = (0 ..< 65).map { Vertex(id: $0, probe: probe) }
                let graph = InlineGraph(vertices: vertices, edges: vertices.dropFirst().map { (vertices[0], $0) })
                let checked = try graph.withTaskCancellation { $0 }
                let forest = try #require(checked.rootedForest())
                probe.remaining = stop
                let index = forest.ancestorIndex()
                probe.remaining = nil
                #expect(Task.isCancelled)
                #expect(probe.lateHashes == 0)
                #expect(index.parent(of: vertices[1]) == nil)
            }.value
        }
    }
}
