import Graphs
import Testing

struct IndexedNavigationTests {
    private final class Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        let arcs = [(0, 3), (0, 1), (3, 2), (2, 4), (0, 5)]
        var reads = 0

        func vertices() -> Range<Int> { 0 ..< 7 }
        func edges() -> Range<Int> { arcs.indices }
        func outgoingEdges(of vertex: Int) -> [Int] { arcs.indices.filter { arcs[$0].0 == vertex } }
        func source(of edge: Int) -> Int? {
            reads += 1
            return arcs[edge].0
        }

        func destination(of edge: Int) -> Int? {
            reads += 1
            return arcs[edge].1
        }
    }

    @Test func navigationUsesOnlyTheIndex() throws {
        let input = Input()
        let forest = try #require(input.rootedForest())
        let tree = try #require(forest.tree(containing: 0))
        let branch = try #require(tree.subtree(rootedAt: 3))
        input.reads = 0
        #expect(forest.parent(of: 4) == 2)
        #expect(Array(forest.ancestors(of: 4)) == [2, 3, 0])
        #expect(Array(forest.children(of: 0)) == [3, 1, 5])
        #expect(forest.parent(of: 6) == nil)
        #expect(Array(forest.children(of: 9)).isEmpty)
        #expect(Array(forest.ancestors(of: 9)).isEmpty)
        #expect(tree.parent(of: 3) == 0)
        #expect(Array(tree.children(of: 0)) == [3, 1, 5])
        #expect(branch.parent(of: 3) == nil)
        #expect(Array(branch.ancestors(of: 4)) == [2, 3])
        #expect(Array(branch.children(of: 0)).isEmpty)
        #expect(input.reads == 0)
    }

    @Test func ancestorIterationLooksUpOnlyItsStartingVertex() throws {
        final class Vertex: Hashable {
            var hashed = false

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hashed = true
                hasher.combine(ObjectIdentifier(self))
            }
        }

        let vertices = (0 ... 32).map { _ in Vertex() }
        let graph = InlineGraph(edges: zip(vertices, vertices.dropFirst()))
        let forest = try #require(graph.rootedForest())
        let tree = try #require(forest.tree(containing: vertices[0]))
        for vertex in vertices { vertex.hashed = false }

        var ancestors = forest.ancestors(of: vertices[32]).makeIterator()
        let chain = tree.ancestors(of: vertices[32])
        #expect(!vertices.contains { $0.hashed })
        #expect(ancestors.next() == vertices[31])
        #expect(Array(chain) == Array(vertices.dropLast().reversed()))
        #expect(!vertices.dropLast().contains { $0.hashed })
    }

    @Test func nilCanBeAnIntermediateAncestor() throws {
        let vertices: [Int?] = [0, nil, 1, 2]
        let input = InlineGraph(vertices: vertices, edges: [(0, nil), (nil, 1), (0, 2)])
        let tree = try #require(input.rooted(at: 0))
        #expect(tree.parent(of: 1) == .some(nil))
        #expect(Array(tree.ancestors(of: 1)) == [nil, 0])
        #expect(Array(tree.children(of: 0)) == [nil, 2])
    }

    @Test func cancellationStopsBothDirectionsBetweenSteps() async throws {
        try await Task {
            let input = Input()
            let forest = try #require(try input.withTaskCancellation { $0.rootedForest() })
            let tree = try #require(forest.tree(containing: 0))
            var parents = forest.ancestors(of: 4).makeIterator()
            var children = tree.children(of: 0).makeIterator()
            #expect(parents.next() == 2)
            #expect(children.next() == 3)
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(parents.next() == nil)
            #expect(children.next() == nil)
            #expect(forest.parent(of: 4) == nil)
            #expect(Array(forest.children(of: 0)).isEmpty)
            #expect(Array(tree.ancestors(of: 4)).isEmpty)
        }.value
    }
}
