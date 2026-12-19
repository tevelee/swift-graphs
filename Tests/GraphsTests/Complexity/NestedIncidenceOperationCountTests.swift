import Graphs
import Testing

struct NestedIncidenceOperationCountTests {
    @Test func eachSelectionChecksTheIncidenceOnce() {
        let input = CountedGraph(vertices: 2, arcs: [(0, 1)])
        var calls = 0
        func step<G: BidirectionalGraph & VertexListGraph>(_ graph: G) -> InducedSubgraph<FilteredGraphView<G>>
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            graph.filterEdges { _ in
                calls += 1
                return true
            }.induced(by: [0, 1])
        }

        func check<G: BidirectionalGraph & EdgeListGraph>(_ graph: G, depth: Int)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            func measure(_ row: @autoclosure () -> [Int]) {
                let sources = input.sources.count
                let destinations = input.destinations.count
                calls = 0
                #expect(row() == [0])
                #expect(calls == depth)
                #expect(input.sources.count - sources + input.destinations.count - destinations == 1)
            }
            measure(Array(graph.outgoingEdges(of: 0)))
            measure(Array(graph.incomingEdges(of: 1)))
            measure(Array(graph.edges()))
        }

        let first = step(input)
        let second = step(first)
        check(first, depth: 1)
        check(second, depth: 2)
        check(step(step(second)), depth: 4)
    }
}
