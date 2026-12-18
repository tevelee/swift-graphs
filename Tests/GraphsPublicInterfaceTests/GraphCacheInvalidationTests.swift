import Graphs
import Testing

struct GraphCacheInvalidationTests {
    private static let capacities: [Int?] = [nil, 1, 3]

    private final class Chain: BinaryIncidenceGraph, BidirectionalGraph, AdjacencyGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        var reads: [Int] = []
        var onRead: (() -> Void)?

        private func read(_ vertex: Int) -> Int {
            reads.append(vertex)
            onRead?()
            return vertex
        }

        func outgoingEdges(of vertex: Int) -> [Int] { [read(vertex)] }
        func incomingEdges(of vertex: Int) -> [Int] { [read(vertex) - 1] }
        func adjacentVertices(of vertex: Int) -> [Int] { [read(vertex) + 1] }
        func leftEdge(of vertex: Int) -> Int? { nil }
        func rightEdge(of vertex: Int) -> Int? { read(vertex) }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { edge + 1 }
    }

    enum Row: CaseIterable, Sendable {
        case outgoing, incoming, adjacent, binary
    }

    @Test(arguments: Row.allCases, capacities)
    func invalidationThroughACopyAlsoDropsPendingRows(_ row: Row, capacity: Int?) {
        let base = Chain()
        let graph = capacity.map { base.memoized(capacity: $0) } ?? base.memoized()
        let copy = graph
        func read(_ vertex: Int) {
            switch row {
                case .outgoing: #expect(graph.outgoingEdges(of: vertex) == [vertex])
                case .incoming: #expect(graph.incomingEdges(of: vertex) == [vertex - 1])
                case .adjacent: #expect(graph.adjacentVertices(of: vertex) == [vertex + 1])
                case .binary: #expect(graph.rightEdge(of: vertex) == vertex)
            }
        }
        base.onRead = {
            base.onRead = nil
            copy.invalidate()
            read(2)
        }
        read(1)
        read(2)
        read(1)
        read(1)
        #expect(base.reads == [1, 2, 1])
    }
}
