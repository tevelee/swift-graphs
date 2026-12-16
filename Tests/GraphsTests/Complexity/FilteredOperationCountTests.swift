import Graphs
import Testing

struct FilteredOperationCountTests {
    /// An edge list with one representative per pair and no vertex listing.
    /// Even offsets are representatives, odd offsets are reverse incidences.
    private struct Roads: UndirectedIncidenceGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let graph: CountedGraph

        init(_ roads: [(Int, Int)]) {
            let arcs = roads.flatMap { u, v in [(u, v), (v, u)] }
            graph = CountedGraph(vertices: roads.count + 1, arcs: arcs)
        }

        func edges() -> CountedSequence<Int> { CountedSequence(Array(stride(from: 0, to: graph.arcs.count, by: 2))) }
        var edgeCount: Int { graph.arcs.count / 2 }
        func edgeIdentity(of edge: Int) -> Int { edge / 2 }
        func source(of edge: Int) -> Int? { graph.source(of: edge) }
        func destination(of edge: Int) -> Int? { graph.destination(of: edge) }
        func outDegree(of vertex: Int) -> Int { graph.outDegree(of: vertex) }
        func outgoingEdges(of vertex: Int) -> CountedSequence<Int> { graph.outgoingEdges(of: vertex) }
    }

    // Regression budget for hashable vertices. Two edges into the same
    // vertex are enough to expose a repeated scan of its outgoing row.
    @Test(arguments: [1, 2, 8, 64], [false, true])
    func symmetryScansEachDestinationOnce(size: Int, parallel: Bool) {
        let roads = Roads((1 ... size).map { (parallel ? 1 : $0, 0) })
        let reverse = roads.filterEdges { !$0.isMultiple(of: 2) }
        #expect(!reverse.exposesBothIncidences)
        #expect(roads.graph.edgePulls <= size)
        #expect(roads.graph.rows.count <= 1)
        #expect(Array(reverse.edges()) == (0 ..< size).map { $0 * 2 + 1 })
    }

    @Test func preservesLoopsAndPairsWhenBothEndpointsHaveRows() {
        let roads = Roads([(0, 1), (1, 0), (1, 1)])
        #expect(roads.filterEdges { _ in true }.exposesBothIncidences)
        let split = roads.filterEdges { $0 != 4 }
        #expect(!split.exposesBothIncidences)
        #expect(Array(split.edges()).sorted() == [0, 1, 2, 3, 5])
    }
}
