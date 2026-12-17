import Graphs
import Testing

struct InducedOperationCountTests {
    @Test func nestedSelectionsResolveEachEndpointOnlyOnce() {
        let graph = CountedGraph(vertices: 4, arcs: [(0, 1), (0, 2), (1, 1), (3, 0)])
        let first = graph.induced(by: [0, 1, 2])
        let second = first.induced(by: [0, 1, 3])
        let view = second.induced(by: [1, 0, 2]).induced(by: 0 ..< 4)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
        #expect(view.vertices() == [0, 1])
        #expect(view.destination(of: 0) == 1)
        #expect(graph.sources == [0])
        #expect(graph.destinations == [0])
        #expect(view.source(of: 1) == nil)
        #expect(view.destination(of: 3) == nil)
        #expect(view.source(of: 2) == 1)
        #expect(graph.rows.isEmpty && graph.incomingRows.isEmpty)
        #expect(Array(view.edges()) == [0, 2])
    }
}
