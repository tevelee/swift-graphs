import Graphs
import Testing

struct PlanarityDecisionTests {
    @Test func aMinimalNonplanarGraphPassesTheEulerBound() {
        // K₃,₃ is nonplanar, and every proper subgraph of it is planar.
        for omitted in 0 ... 9 {
            var graph = AdjacencyList()
            let vertices = (0 ..< 6).map { _ in graph.addVertex() }
            for index in 0 ..< 9 where index != omitted {
                graph.addEdge(from: vertices[index / 3], to: vertices[3 + index % 3])
            }
            let planar = omitted < 9
            #expect(graph.satisfiesPlanarEdgeBound())
            #expect(graph.isPlanar() == planar)
            #expect(graph.isPlanar(using: .eulerFormula()) == planar)
            #expect(graph.isPlanar(using: .boyerMyrvold()) == planar)
            #expect(graph.isPlanar(using: .hopcroftTarjan()) == planar)
        }
    }
}
