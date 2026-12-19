import Graphs
import Testing

struct FilteredEdgeListingTests {
    // Each array supports repeated iteration. The graph supplies each array only once.
    private final class Roads: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
        var listings = 0
        var opened: [Int] = []
        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? [0, 1, 2, 3] : []
        }
        func edges() -> [Int] { [0, 2] }
        func outgoingEdges(of vertex: Int) -> [Int] {
            defer { opened.append(vertex) }
            return opened.contains(vertex) ? [] : [[0], [1, 2], [3], []][vertex]
        }
        func source(of edge: Int) -> Int? { (edge + 1) / 2 }
        func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
    }

    private final class Routes: BidirectionalGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var listings = 0
        var reads: [Int] = []
        func edges() -> LazyMapCollection<[Int], Int> {
            listings += 1
            return (listings == 1 ? [0, 1, 2] : []).lazy.map { edge in
                self.reads.append(edge)
                return edge
            }
        }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0, 1] : [2] }
        func incomingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [] : [0, 1, 2] }
        func source(of edge: Int) -> Int? { edge == 2 ? 1 : 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }

    @Test func symmetryKeepsCollectionBackedVerticesAndRows() {
        for mask in 0 ..< 16 {
            let input = Roads()
            let graph = input.filterEdges { mask & (1 << $0) != 0 }
            let kept = (0 ..< 4).filter { mask & (1 << $0) != 0 }
            let paired = kept.allSatisfy { kept.contains($0 ^ 1) }
            #expect(graph.exposesBothIncidences == paired)
            let vertices = Array(graph.vertices())
            #expect(vertices == [0, 1, 2, 3])
            #expect((0 ..< 4).flatMap { graph.outgoingEdges(of: $0) } == kept)
            #expect(Array(graph.edges()) == (paired ? kept.filter { $0.isMultiple(of: 2) } : kept))
            #expect(input.listings == 1)
            #expect(input.opened == [0, 1, 2, 3])
        }
    }

    @Test func readingVerticesFirstLeavesThemAvailableForSymmetry() {
        let input = Roads()
        let graph = input.filterEdges { $0 != 3 }
        #expect(Array(graph.vertices()) == [0, 1, 2, 3])
        #expect(!graph.exposesBothIncidences)
        #expect(Array(graph.edges()) == [0, 1, 2])
        #expect(input.listings == 1)
    }

    @Test func aSplitCanStopAtTheFirstRepresentativeWithoutLosingTheRest() {
        let routes = Routes()
        let graph = routes.undirected().filterEdges { $0.base != 0 || $0.flipped }
        #expect(!graph.exposesBothIncidences)
        #expect(routes.reads == [0])
        #expect(graph.edgeCount == 5)
        #expect(graph.edges().map { 2 * $0.base + ($0.flipped ? 1 : 0) }.sorted() == [1, 2, 3, 4, 5])
        #expect(routes.listings == 1)
    }

    @Test func copiesAndNarrowerFiltersShareRepresentativesOnly() {
        let routes = Routes()
        let graph = routes.undirected().filterEdges { $0.base != 1 }
        let copy = graph
        let reversed = graph.filterEdges { $0.flipped }
        #expect(graph.edgeCount == 2)
        #expect(copy.edges().map(\.base) == [0, 2])
        #expect(reversed.edges().map(\.base) == [0, 2])
        #expect(reversed.edges().map(\.flipped) == [true, true])
        #expect(!reversed.exposesBothIncidences)
        #expect(routes.listings == 1)
    }
}
