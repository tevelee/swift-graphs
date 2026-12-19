import Graphs
import Testing

struct ArrayRowTests {
    // Each array supports repeated iteration. Requesting it from the graph
    // a second time consumes a different (empty) batch.
    final class Input: BidirectionalGraph, VertexListGraph {
        let edges = [(1, 0), (1, 2), (2, 0)]
        private var outgoing: Set<Int> = []
        private var incoming: Set<Int> = []
        private(set) var reopened = false

        var vertexCount: Int { 3 }
        func vertices() -> [Int] { [0, 1, 2] }
        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? { edges[edge].1 }

        func outgoingEdges(of v: Int) -> [Int] {
            guard outgoing.insert(v).inserted else {
                reopened = true
                return []
            }
            return edges.indices.filter { edges[$0].0 == v }
        }

        func incomingEdges(of v: Int) -> [Int] {
            guard incoming.insert(v).inserted else {
                reopened = true
                return []
            }
            return edges.indices.filter { edges[$0].1 == v }
        }
    }

    @Test func aFilteredLookupLeavesTheOriginalEdgesForTraversal() {
        let input = Input()
        let graph = input.filterEdges { $0 != 2 }.memoized()
        #expect(graph.edge(from: 1, to: 0) == 0)
        #expect(graph.edge(from: 1, to: 2) == 1)
        #expect(graph.outgoingEdges(of: 1) == [0, 1])
        #expect(!input.reopened)
    }

    @Test(arguments: [false, true])
    func filteringOneDirectionKeepsTheOppositeInput(incomingFirst: Bool) {
        let input = Input()
        let graph = input.undirected().filterEdges { !$0.flipped }.memoized()
        if incomingFirst { #expect(graph.incomingEdges(of: 2).map(\.base) == [1]) }
        #expect(graph.outgoingEdges(of: 2).map(\.base) == [2])
        #expect(graph.incomingEdges(of: 2).map(\.base) == [1])
        #expect(!input.reopened)
    }
}
