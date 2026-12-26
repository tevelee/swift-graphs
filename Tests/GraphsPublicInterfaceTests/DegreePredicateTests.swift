import Graphs
import Testing

struct DegreePredicateTests {
    @Test func isolationChecksOnlyTheQueriedVertex() {
        let graph = InlineGraph(vertices: 0 ... 100) { vertex in vertex < 99 ? [vertex + 1] : [] }
        var examined: [Int] = []
        let roads = graph.indexingIncomingEdges().undirected().filterEdges { edge in
            examined.append(edge.base.source)
            return true
        }
        #expect(roads.isIsolated(vertex: 100))
        #expect(examined.isEmpty)
        examined.removeAll()
        #expect(!roads.isIsolated(vertex: 0))
        #expect(examined == [0])
    }

    @Test func aSingleVisibleDirectionStillConnectsBothEndpoints() {
        let roads = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges().undirected().filterEdges { $0.flipped }
        #expect(roads.isSource(vertex: 1))
        #expect(roads.isSink(vertex: 0))
        #expect(!roads.isIsolated(vertex: 0))
        #expect(!roads.isIsolated(vertex: 1))
    }

    @Test(arguments: ["source", "sink", "isolated"])
    func anInterruptedDegreeDoesNotProveAbsence(query: String) async {
        await Task {
            let graph = InlineGraph(edges: [(0, 0)]).indexingIncomingEdges()
            let completed = try? graph.withTaskCancellation { view in
                let cancelling = view.filterEdges { _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return true
                }
                switch query {
                    case "source": #expect(!cancelling.isSource(vertex: 0))
                    case "sink": #expect(!cancelling.isSink(vertex: 0))
                    default: #expect(!cancelling.isIsolated(vertex: 0))
                }
                return true
            }
            #expect(completed == nil)
        }.value
    }
}
