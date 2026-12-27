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

extension DegreePredicateTests {
    @Test func aSinkQueryStopsAtTheFirstNeighbor() throws {
        var pulled: [Int] = []
        let graph = LazyIncidenceGraph { (source: Int) in
            sequence(first: source + 1) { $0 < 16 ? $0 + 1 : nil }.lazy.map { target in
                pulled.append(target)
                return target
            }
        }

        func isSink<G: IncidenceGraph>(_ graph: G) -> Bool where G.VertexDescriptor == Int {
            graph.isSink(vertex: 0)
        }

        #expect(!isSink(graph))
        #expect(pulled == [1])
        pulled.removeAll()
        #expect(try !graph.withVertices(0 ... 16).withTaskCancellation { isSink($0) })
        #expect(pulled == [1])
        pulled.removeAll()
        #expect(!isSink(graph.induced(by: [0, 3, 5])))
        #expect(pulled == [1, 2, 3])
    }

    @Test func sourceAndSinkStopAtTheFirstVisibleIncidence() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3), (1, 0), (2, 0), (3, 0)]).indexingIncomingEdges()
        var reads = 0
        let visible = graph.filterEdges { edge in
            reads += 1
            return edge.source != 1 && edge.destination != 1
        }
        #expect(!visible.isSource(vertex: 0))
        #expect(reads == 2)
        reads = 0
        #expect(!visible.isSink(vertex: 0))
        #expect(reads == 2)
        reads = 0
        #expect(!visible.reversed().isSource(vertex: 0))
        #expect(reads == 2)
        reads = 0
        #expect(
            graph.filterEdges { _ in
                reads += 1
                return false
            }.isSink(vertex: 0)
        )
        #expect(reads == 3)
    }

    @Test func storedDegreesAvoidOpeningRows() {
        final class Loop: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var opened = 0

            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { edge }
            func outDegree(of vertex: Int) -> Int { 1 }
            func inDegree(of vertex: Int) -> Int { 1 }

            func outgoingEdges(of vertex: Int) -> [Int] {
                opened += 1
                return [vertex]
            }

            func incomingEdges(of vertex: Int) -> [Int] { outgoingEdges(of: vertex) }
        }

        let graph = Loop()
        #expect(!graph.isSource(vertex: 0))
        #expect(!graph.isSink(vertex: 0))
        #expect(graph.opened == 0)
    }
}
