import Graphs
import Testing

struct FilteredIterationCancellationTests {
    struct Input: VertexListGraph, EdgeListGraph, BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let size: Int
        func vertices() -> Range<Int> { 0 ..< size }
        func edges() -> Range<Int> { 0 ..< size }
        func outgoingEdges(of vertex: Int) -> Range<Int> { 0 ..< (vertex == 0 ? size : 0) }
        func incomingEdges(of vertex: Int) -> Range<Int> { 0 ..< (vertex == 1 ? size : 0) }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }

    enum Read: CaseIterable {
        case vertices, vertexCount, edges, edgeCount, outgoing, incoming, neighbors, outDegree, inDegree
    }

    @Test(arguments: Read.allCases)
    func cancellationEndsAScanEvenIfNothingMatches(_ read: Read) async {
        await Task {
            var inspected: [Int] = []
            func reject(_ item: Int) -> Bool {
                inspected.append(item)
                if item == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return false
            }

            let graph = Input(size: 8)
            let listing = read == .vertices || read == .vertexCount
            let filtered = listing ? graph.filterVertices(where: reject) : graph.filterEdges(where: reject)
            let finished: Void? = try? filtered.withTaskCancellation { checked in
                switch read {
                    case .vertices: #expect(Array(checked.vertices()).isEmpty)
                    case .vertexCount: #expect(checked.vertexCount == 0)
                    case .edges: #expect(Array(checked.edges()).isEmpty)
                    case .edgeCount: #expect(checked.edgeCount == 0)
                    case .outgoing: #expect(Array(checked.outgoingEdges(of: 0)).isEmpty)
                    case .incoming: #expect(Array(checked.incomingEdges(of: 1)).isEmpty)
                    case .neighbors: #expect(Array(checked.adjacentVertices(of: 0)).isEmpty)
                    case .outDegree: #expect(checked.outDegree(of: 0) == 0)
                    case .inDegree: #expect(checked.inDegree(of: 1) == 0)
                }
            }
            #expect(finished == nil)
            #expect(inspected == [0, 1, 2])

            inspected.removeAll()
            if listing {
                _ = Array(filtered.vertices())
            } else {
                _ = Array(filtered.outgoingEdges(of: 0))
            }
            #expect(inspected == Array(0 ..< 8))
        }.value
    }

    @Test(arguments: [false, true])
    func cancellingAnEarlierPredicateSkipsTheRestOfTheChain(vertices: Bool) async {
        await Task {
            var later = 0
            let cancel: (Int) -> Bool = { _ in
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            let observe: (Int) -> Bool = { _ in
                later += 1
                return true
            }
            let graph = Input(size: 8)
            let view =
                vertices
                ? graph.filterVertices(where: cancel).filterVertices(where: observe)
                : graph.filterEdges(where: cancel).filterEdges(where: observe)
            let finished: Void? = try? view.withTaskCancellation { checked in
                #expect(Array(checked.outgoingEdges(of: 0)).isEmpty)
            }
            #expect(finished == nil)
            #expect(later == 0)
        }.value
    }
}
