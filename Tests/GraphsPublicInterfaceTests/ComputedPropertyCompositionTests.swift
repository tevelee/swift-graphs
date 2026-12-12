import Graphs
import Testing

struct ComputedPropertyCompositionTests {
    private enum Fare: VertexProperty, EdgeProperty { static let defaultValue = 0 }
    private enum Tax: VertexProperty, EdgeProperty { static let defaultValue = 0 }
    private enum Discount: VertexProperty, EdgeProperty { static var defaultValue: Int? { 1 } }

    private struct ClientGraph: MutablePropertyGraph {
        typealias VertexDescriptor = AdjacencyList.VertexDescriptor
        typealias EdgeDescriptor = AdjacencyList.EdgeDescriptor
        var graph = AdjacencyList()

        mutating func addVertex() -> VertexDescriptor { graph.addVertex() }
        mutating func remove(vertex: VertexDescriptor) { graph.remove(vertex: vertex) }
        mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            graph.addEdge(from: source, to: destination)
        }
        mutating func remove(edge: EdgeDescriptor) { graph.remove(edge: edge) }
        subscript(vertex: VertexDescriptor) -> VertexPropertyValues {
            get { graph[vertex] }
            set { graph[vertex] = newValue }
        }
        subscript(edge: EdgeDescriptor) -> EdgePropertyValues {
            get { graph[edge] }
            set { graph[edge] = newValue }
        }
    }

    @Test func mutablePropertiesImplyBothAggregateCapabilities() {
        func addPair<G: MutableGraph>(to graph: inout G) -> G.VertexDescriptor {
            let vertex = graph.addVertex()
            let other = graph.addVertex()
            graph.addEdge(from: vertex, to: other)
            return vertex
        }
        func properties<G: PropertyGraph>(of graph: G, at vertex: G.VertexDescriptor) -> G.VertexProperties {
            graph[vertex]
        }
        func populate<G: MutablePropertyGraph>(_ graph: inout G) -> G.VertexProperties {
            let vertex = addPair(to: &graph)
            return properties(of: graph, at: vertex)
        }

        var client = ClientGraph()
        let defaults = populate(&client)
        #expect(defaults[Fare.self] == 0)
        let graph = client.graph
        var vertices = graph.withVertexProperty(for: Tax.self) { _, _ in 3 }
        var edges = graph.withEdgeProperty(for: Tax.self) { _, _ in 4 }
        let vertex = addPair(to: &vertices)
        _ = addPair(to: &edges)
        #expect(vertices[vertex][Tax.self] == 3)
        #expect(edges.edgeCount == 2)
    }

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
