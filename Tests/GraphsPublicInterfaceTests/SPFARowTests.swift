#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct SPFARowTests {
        private final class Line: IncidenceGraph, VertexListGraph {
            let listing = AnyIterator([0, 1].makeIterator())
            let vertexCount = 2
            func vertices() -> AnyIterator<Int> { listing }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 1 ? [0] : [] }
            func source(of edge: Int) -> Int? { 1 }
            func destination(of edge: Int) -> Int? { 0 }
        }

        @Test func spfaRetainsTheRemainingSources() {
            let rows = Array(Line().shortestPathRows(using: .spfa(weight: .uniform(1))))
            #expect(rows.map(\.source) == [0, 1])
            #expect(rows.first?.distance(to: 1) == .infinite)
            #expect(rows.last?.distance(to: 0) == .finite(1))
        }
    }
#endif
