import Graphs
import Testing

struct ComputedPropertyCompositionTests {
    private enum Fare: VertexProperty, EdgeProperty { static let defaultValue = 0 }
    private enum Tax: VertexProperty, EdgeProperty { static let defaultValue = 0 }
    private enum Discount: VertexProperty, EdgeProperty { static var defaultValue: Int? { 1 } }

    @Test func stackedEdgePropertiesForwardStoredAndComputedValues() throws {
        var graph = AdjacencyList()
        let start = graph.addVertex()
        let end = graph.addVertex()
        let edge = try #require(graph.addEdge(from: start, to: end) { $0[Fare.self] = 7 })

        var computations = 0
        let taxed = graph.withEdgeProperty(for: Tax.self) { edge, graph in
            computations += 1
            return graph[edge][Fare.self] * 2
        }
        let view = taxed.withEdgeProperty(for: Discount.self) { _, _ in 5 }

        #expect(view[edge][Fare.self] == 7)
        #expect(view[edge][Discount.self] == 5)
        #expect(computations == 0)
        #expect(view[edge][Tax.self] == 14)
        #expect(computations == 1)

        let overridden = view.withEdgeProperty(for: Fare.self) { _, _ in 9 }
        #expect(overridden[edge][Fare.self] == 9)
        #expect(view[edge][Fare.self] == 7)
        var detached = overridden[edge]
        detached[Discount.self] = 3
        #expect(detached[Discount.self] == 3)
        detached[Discount.self] = nil
        #expect(detached[Discount.self] == nil)
        #expect(view[edge][Discount.self] == 5)
    }

    @Test func vertexPropertiesComposeThroughAGenericGraph() {
        func addingTax<G: Graph>(to graph: G) -> ComputedVertexPropertyGraph<G, Tax> {
            graph.withVertexProperty(for: Tax.self) { _, _ in 2 }
        }
        var graph = AdjacencyList()
        let stop = graph.addVertex { $0[Fare.self] = 7 }
        let taxed = addingTax(to: graph)
        let discounted = taxed.withVertexProperty(for: Discount.self) { _, _ in nil }
        #expect(discounted[stop][Fare.self] == 7)
        #expect(discounted[stop][Tax.self] == 2)
        #expect(discounted[stop][Discount.self] == nil)

        var detached = discounted[stop]
        detached[Fare.self] = 11
        #expect(detached[Fare.self] == 11)
        #expect(discounted[stop][Fare.self] == 7)
    }

    @Test func aGraphWithoutStoredPropertiesUsesKeyDefaults() {
        struct Stop {}
        let line = LazyIncidenceGraph { (_: Stop) in [Stop]() }
        let view = line.withVertexProperty(for: Fare.self) { _, _ in 8 }
        #expect(view[Stop()][Fare.self] == 8)
        #expect(view[Stop()][Discount.self] == 1)
    }
}
