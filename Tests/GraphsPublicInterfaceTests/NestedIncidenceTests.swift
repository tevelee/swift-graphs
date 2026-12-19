import Graphs
import Testing

struct NestedIncidenceTests {
    // Clients can reuse a filtered sequence while interpreting its descriptors differently.
    private struct Redirected: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>

        func outgoingEdges(of vertex: Int) -> FilteredGraphView<InlineGraph<Int, SimpleEdge<Int>>>.OutgoingEdges {
            InlineGraph(edges: [(0, 1)]).filterEdges { _ in true }.outgoingEdges(of: vertex)
        }

        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 1 : 0 }
        func source(of edge: EdgeDescriptor) -> Int? { edge.source }
        func destination(of edge: EdgeDescriptor) -> Int? { 2 }
    }

    @Test func aClientCanRedirectTheSameIncidence() {
        let graph = Redirected()
        #expect(graph.induced(by: [0, 1]).outDegree(of: 0) == 0)
        #expect(graph.induced(by: [0, 2]).outDegree(of: 0) == 1)
    }

    @Test func aSortedPairedRowStillChecksEachVertexRestriction() {
        let input = InlineGraph(edges: [(0, 1), (0, 2), (0, 3), (0, 1), (1, 0)]).indexingIncomingEdges().undirected()
        let selection = input.filterEdges { !$0.flipped }
            .filterVertices { $0 != 2 }
            .filterVertices { $0 != 3 }
        let cached = selection.orderingOutgoingEdges { $0.base.destination > $1.base.destination }.memoized()
        for _ in 0 ..< 2 {
            #expect(cached.outgoingEdges(of: 0).map(\.base.destination) == [1, 1])
            #expect(cached.incomingEdges(of: 0).map(\.base.source) == [1])
            #expect(cached.outgoingEdges(of: 2).isEmpty)
            #expect(cached.edge(from: 0, to: 3) == nil)
            cached.invalidate()
        }
    }

    @Test func reversedRowsCarryTheCorrectEndpoint() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 3)
            (0, 1, 5)
            (1, 1, 7)
            (2, 1, 11)
        }
        let view = graph.filterEdges { _ in true }.induced(by: [0, 1, 2]).reversed().induced(by: [0, 1])
        let expected = graph.incomingEdges(of: 1).filter { graph[$0] != 11 }
        #expect(Array(view.outgoingEdges(of: 1)) == expected)
        #expect(Array(view.incomingEdges(of: 0)) == Array(graph.outgoingEdges(of: 0)))
        let hidden = try #require(graph.edges().first { graph[$0] == 11 })
        #expect(view.destination(of: hidden) == nil)
    }

    @Test(arguments: [false, true])
    func cancellingAnInnerFilterStopsTheOuterRow(incoming: Bool) async {
        await Task {
            let input = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges()
            var checks = 0
            let result = try? input.withTaskCancellation { graph in
                let inner = graph.filterEdges { _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return true
                }.induced(by: [0, 1])
                let outer = inner.filterEdges { _ in
                    checks += 1
                    return true
                }
                let row = incoming ? Array(outer.incomingEdges(of: 1)) : Array(outer.outgoingEdges(of: 0))
                #expect(row.isEmpty)
                return row
            }
            #expect(result == nil)
            #expect(checks == 0)
        }.value
    }
}
