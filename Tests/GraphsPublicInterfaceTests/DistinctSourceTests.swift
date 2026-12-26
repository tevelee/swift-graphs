import Graphs
import Testing

struct DistinctSourceTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>

        var listings = 0
        var rows: [Int] = []
        var vertexCount: Int { 3 }

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator([2, 0, 1, 0, 1].makeIterator())
        }

        func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
            rows.append(vertex)
            let destinations = [[1, 0, 1], [0], []][vertex]
            return destinations.map { EdgeDescriptor(source: vertex, destination: $0) }
        }

        func source(of edge: EdgeDescriptor) -> Int? { edge.source }
        func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
    }

    @Test func copiesEachRowOnceButKeepsParallelEdges() {
        let input = Input()
        let copy = InlineGraph(input)
        #expect(input.listings == 1)
        #expect(input.rows == [2, 0, 1])
        #expect(Array(copy.vertices()) == [2, 0, 1])
        #expect(copy.edgeCount == 4)
        #expect(Array(copy.successors(of: 0)) == [1, 0, 1])
        #expect(Array(copy.successors(of: 1)) == [0])
    }

    @Test func computesOneWeightPerEdgeOccurrence() {
        let input = Input()
        var priced: [Int] = []
        let copy = WeightedGraph(
            input,
            weight: .edge { edge in
                priced.append(edge.destination)
                return priced.count
            }
        )
        #expect(input.listings == 1)
        #expect(input.rows == [2, 0, 1])
        #expect(priced == [1, 0, 1, 0])
        #expect(Array(copy.vertices()) == [2, 0, 1])
        #expect(copy.outgoingEdges(of: 0).map { copy[$0] } == [1, 2, 3])
        #expect(copy.outgoingEdges(of: 1).map { copy[$0] } == [4])
    }

    @Test func indexesWeakNeighborsOncePerSource() {
        let input = Input()
        let index = input.weakNeighborIndex()
        #expect(input.listings == 1)
        #expect(input.rows == [2, 0, 1])
        #expect(index[2]?.isEmpty == true)
        #expect(index[0].map(Array.init) == [1, 0])
        #expect(index[1].map(Array.init) == [0])
    }
}
