import Graphs
import Testing

struct TreeRowTests {
    @Test func theDepotMayBeListedAfterItsStops() throws {
        let routes = [[], [2], [], [1, 0]]
        var reads: [Int] = []
        let graph = LazyIncidenceGraph(neighbors: { (v: Int) -> [Int] in
            reads.append(v)
            return routes[v]
        }).withVertices(routes.indices)
        let tree = try #require(graph.rooted(at: 3))
        #expect(tree.depth(of: 2) == 2 && tree.parent(of: 2) == 1)
        #expect(tree.subtree(rootedAt: 1)?.vertexCount == 2)
        #expect(reads == [3, 1, 2, 0])

        let stops = routes + [[]]
        let mixed = LazyIncidenceGraph(neighbors: { stops[$0] }).withVertices(stops.indices)
        let forest = try #require(mixed.rootedForest())
        #expect(forest.trees.map(\.root) == [3, 4])
        #expect(forest.trees.map(\.vertexCount) == [4, 1])
    }

    @Test func rejectLoopsParallelEdgesCyclesAndJoins() {
        for routes in [[[0]], [[1, 1], []], [[1], [0]], [[2], [2], []]] {
            let graph = LazyIncidenceGraph(neighbors: { routes[$0] }).withVertices(routes.indices)
            #expect(graph.rooted(at: 0) == nil)
            #expect(graph.rootedForest() == nil)
        }
    }

    private final class Line: Tree, UndirectedIncidenceGraph, VertexListGraph {
        struct Link {
            let from: Int
            let to: Int
        }

        var listings = 0
        var rows: [Int] = []

        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? [2, 1, 0] : []
        }

        func outgoingEdges(of v: Int) -> [Link] {
            rows.append(v)
            return [[1], [0, 2], [1]][v].map { Link(from: v, to: $0) }
        }

        func source(of edge: Link) -> Int? { edge.from }
        func destination(of edge: Link) -> Int? { edge.to }
        func edgeIdentity(of edge: Link) -> Int { min(edge.from, edge.to) }
    }

    @Test func pathsAndComponentValuesReuseTheListing() throws {
        let input = Line()
        let tree = try #require(input.tree())
        #expect(tree.path(from: 0, to: 2)?.edges.map(\.to) == [1, 2])
        #expect(tree.path(from: 2, to: 0)?.edges.map(\.to) == [1, 0])
        #expect(input.listings == 1 && input.rows == [2, 1, 0])

        let forest = try #require(Line().forest())
        #expect(forest.treeCount == 1 && forest.tree(containing: 0)?.edgeCount == 2)
        let line = Line()
        #expect(line.distanceSums() == [0: 3, 1: 2, 2: 3])
        #expect(line.listings == 1 && line.rows == [2, 1, 0])
        #expect(Line().eccentricities().radius == .finite(1))
    }
}
