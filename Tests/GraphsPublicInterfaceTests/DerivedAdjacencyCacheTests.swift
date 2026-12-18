import Graphs
import Testing

struct DerivedAdjacencyCacheTests {
    final class Input: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var rows: [Int] = []
        var destinations: [Int] = []
        var onDestination: (() -> Void)?

        func outgoingEdges(of vertex: Int) -> [Int] {
            rows.append(vertex)
            return vertex == 0 ? [0, 1, 2, 3] : []
        }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 4 : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            destinations.append(edge)
            onDestination?()
            return [2, 1, 2, 0][edge]
        }
    }

    @Test(arguments: [nil, 0, 1, 2] as [Int?])
    func repeatedQueriesShareResolvedEndpoints(capacity: Int?) {
        let base = Input()
        let graph = capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        let copy = graph
        let edges = [0, 1, 2, 3]
        #expect(graph.outgoingEdges(of: 0) == edges)
        #expect(base.destinations.isEmpty)
        #expect(copy.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(base.rows.count == (capacity == 0 ? 3 : 1))
        #expect(base.destinations == (capacity == 0 ? edges + edges : edges))
        copy.invalidate()
        base.destinations = []
        #expect(graph.adjacentVertices(of: 0) == [2, 1, 2, 0])
        #expect(base.destinations == edges)
    }

    @Test func representationsShareOneEvictionOrder() {
        let input = Input()
        let graph = input.memoized(capacity: 2)
        _ = graph.adjacentVertices(of: 0)
        _ = graph.adjacentVertices(of: 1)
        _ = graph.adjacentVertices(of: 0)
        _ = graph.outgoingEdges(of: 2)
        _ = graph.adjacentVertices(of: 0)
        #expect(input.destinations.count == 4)
        _ = graph.outgoingEdges(of: 1)
        #expect(input.rows == [0, 1, 2, 1])
        _ = graph.outgoingEdges(of: 2)
        _ = graph.adjacentVertices(of: 0)
        #expect(input.destinations.count == 8)
    }

    @Test func invalidationDuringProjectionPreservesTheNewRow() {
        let input = Input()
        let graph = input.memoized(capacity: 1)
        input.onDestination = {
            input.onDestination = nil
            graph.invalidate()
            _ = graph.adjacentVertices(of: 1)
        }
        _ = graph.adjacentVertices(of: 0)
        _ = graph.adjacentVertices(of: 1)
        _ = graph.adjacentVertices(of: 0)
        #expect(input.rows == [0, 1, 0])
        #expect(input.destinations.count == 8)
    }
}
