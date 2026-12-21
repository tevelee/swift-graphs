import Graphs
import Testing

private struct ReachableVerticesTests {
    @Test func sourcesCanShareDescendantsAndCycles() {
        let edges = [0: [1, 1], 1: [0, 3], 2: [1], 3: [3]]
        let graph = LazyIncidenceGraph { (vertex: Int) in edges[vertex, default: []] }
        #expect(graph.reachableVertices(from: 0) == [0, 1, 3])
        #expect(graph.reachableVertices(fromAnyOf: [2, 0, 2, 4]) == [0, 1, 2, 3, 4])
        #expect(graph.reachableVertices(fromAnyOf: [Int]()).isEmpty)
    }

    private final class Rows: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let edges: [(Int, Int?)] = [(0, nil), (0, 2), (0, 2), (1, 2), (2, 0), (2, 3)]
        var opened: [Int] = []
        var resolved: [Int] = []

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            opened.append(vertex)
            return AnyIterator(edges.indices.filter { edges[$0].0 == vertex }.makeIterator())
        }

        func outDegree(of vertex: Int) -> Int { edges.count { $0.0 == vertex } }
        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? {
            resolved.append(edge)
            return edges[edge].1
        }
    }

    @Test func overlappingSourcesReadEachRowAndResolveEachEdgeOnce() {
        let graph = Rows()
        let reached = graph.reachableVertices(fromAnyOf: [0, 1, 0])
        #expect(reached == [0, 1, 2, 3])
        #expect(graph.opened.sorted() == [0, 1, 2, 3])
        #expect(graph.resolved.sorted() == Array(graph.edges.indices))
    }

    @Test func depthLimitsApplyIndependentlyToEachDistinctSource() {
        let graph = LazyIncidenceGraph { (vertex: Int) in [vertex + 1] }
        var examined: [Int] = []
        let reached = graph.reachableVertices(
            fromAnyOf: [0, 1, 0],
            using: .dfs().withinDepth(1, revisiting: .whenShallower).observing(.vertexDiscovered) { examined.append($0) }
        )
        #expect(reached == [0, 1, 2])
        #expect(examined == [0, 1, 1, 2])
        #expect(graph.reachableVertices(from: 0, using: .bfs().allowingTraversal { $0.to <= 2 }) == [0, 1, 2])
    }
}
