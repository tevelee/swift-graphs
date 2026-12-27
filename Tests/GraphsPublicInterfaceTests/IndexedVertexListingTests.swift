import Graphs
import Testing

struct IndexedVertexListingTests {
    private struct Isolates<Listing: Collection>: VertexListGraph, IncidenceGraph where Listing.Element == Int {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let listing: Listing

        func vertices() -> Listing { listing }
        func outgoingEdges(of vertex: Int) -> [Int] { [] }
        func outDegree(of vertex: Int) -> Int { 0 }
        func source(of edge: Int) -> Int? { nil }
        func destination(of edge: Int) -> Int? { nil }
    }

    @Test func sparseSelectionsCheckOnlyDistinctPresentCandidates() throws {
        func check<L: Collection>(_ listing: L) throws where L.Element == Int {
            var inspected: [Int] = []
            let graph = Isolates(listing: listing).filterVertices { vertex in
                inspected.append(vertex)
                return vertex != 2
            }
            let candidates = [7, 2, 8, 7, 0]
            #expect(graph.induced(by: candidates).vertices() == [7, 0])
            #expect(inspected.sorted() == [0, 2, 7])
            inspected.removeAll()
            try graph.withTaskCancellation { checked in
                #expect(checked.induced(by: candidates).vertices() == [7, 0])
            }
            #expect(inspected.sorted() == [0, 2, 7])
        }
        try check(Set(0 ... 7))
        try check(Dictionary(uniqueKeysWithValues: (0 ... 7).map { ($0, true) }).keys)
        try check(0 ... 7)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test func missingComplementEndpointsSkipUnrelatedVertices() throws {
            var inspected: [Int] = []
            let graph = Isolates(listing: Set(0 ... 7)).filterVertices { vertex in
                inspected.append(vertex)
                return vertex != 2
            }
            try graph.withTaskCancellation { checked in
                let complement = checked.complement()
                #expect(complement.edge(from: 7, to: 8) == nil)
                #expect(inspected == [7])
                inspected.removeAll()
                #expect(complement.outDegree(of: 8) == 0)
                #expect(inspected.isEmpty)
                #expect(complement.inDegree(of: 2) == 0)
                #expect(inspected == [2])
            }
        }
    #endif
}
