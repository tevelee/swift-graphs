import Graphs
import Testing

@Test func orderingChangesTiesWithoutDroppingEdges() {
    let g = InlineGraph(edges: [(0, 2), (0, 1), (0, 1), (2, 3), (1, 3)])
    let sorted = g.orderingOutgoingEdges { $0.destination < $1.destination }
    #expect(Array(sorted.successors(of: 0)) == [1, 1, 2])
    #expect(sorted.shortestPath(from: 0, to: 3)?.vertices == [0, 1, 3])
    #expect(g.shortestPath(from: 0, to: 3)?.vertices == [0, 2, 3])
    #expect(sorted.outDegree(of: 0) == 3 && sorted.edgeCount == 5 && sorted.vertexCount == 4)
}

@MainActor
@Test func interruptedSortPreservesTieOrderOnRetry() async throws {
    final class Row: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let edges = AnyIterator((0 ..< 128).reversed().makeIterator())
        var reads = 0

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            guard vertex == 0 else { return AnyIterator { nil } }
            reads += 1
            return edges
        }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 128 : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }

    let input = Row()
    var comparisons = 0
    let graph = try input.withTaskCancellation { base in
        base.orderingOutgoingEdges { left, right in
            comparisons += 1
            if comparisons == 32 { withUnsafeCurrentTask { $0?.cancel() } }
            return left % 4 < right % 4
        }.memoized()
    }
    await Task { @MainActor in
        #expect(graph.outgoingEdges(of: 0).isEmpty)
    }.value
    #expect(comparisons == 32)

    // Each tie group must still follow the original descending sequence.
    let expected = (0 ..< 4).flatMap { key in
        (0 ..< 128).reversed().filter { $0 % 4 == key }
    }
    #expect(graph.edge(from: 0, to: 1) == expected.first)
    #expect(graph.outgoingEdges(of: 0) == expected)
    #expect(input.reads == 1)
}
