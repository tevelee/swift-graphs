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
        var modifications = 0

        mutating func addVertex() -> VertexDescriptor { graph.addVertex() }
        mutating func remove(vertex: VertexDescriptor) { graph.remove(vertex: vertex) }
        mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            graph.addEdge(from: source, to: destination)
        }
        mutating func remove(edge: EdgeDescriptor) { graph.remove(edge: edge) }
        subscript(vertex: VertexDescriptor) -> VertexPropertyValues {
            get { graph[vertex] }
            set { graph[vertex] = newValue }
            _modify {
                modifications += 1
                yield &graph[vertex]
            }
        }
        subscript(edge: EdgeDescriptor) -> EdgePropertyValues {
            get { graph[edge] }
            set { graph[edge] = newValue }
            _modify {
                modifications += 1
                yield &graph[edge]
            }
        }
    }

    @Test func computedViewsForwardEditsToStoredProperties() throws {
        var graph = ClientGraph()
        let start = graph.addVertex()
        let end = graph.addVertex()
        let added = graph.addEdge(from: start, to: end)
        let edge = try #require(added)

        var stops = graph.withEdgeProperty(for: Tax.self) { _, _ in 3 }
        var routes = graph.withVertexProperty(for: Tax.self) { _, _ in 4 }
        stops[start][Fare.self] += 5
        routes[edge][Fare.self] += 7

        #expect(stops.base[start][Fare.self] == 5)
        #expect(routes.base[edge][Fare.self] == 7)
        #expect(graph[start][Fare.self] == 0)
        #expect(graph[edge][Fare.self] == 0)
        #if compiler(>=6.2)
            #expect(stops.base.modifications == 1)
            #expect(routes.base.modifications == 1)
        #endif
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

    @Test func changingAComputedVertexValueOnlyOverridesThatCopy() {
        var graph = AdjacencyList()
        let stop = graph.addVertex { $0[Fare.self] = 4 }
        var reads = 0
        let priced = graph.withVertexProperty(for: Fare.self) { vertex, base in
            reads += 1
            return base[vertex][Fare.self] * 2
        }
        let original = priced[stop]
        var edited = original
        edited[Tax.self] = 1
        edited[Fare.self] += 3
        #expect(edited[Fare.self] == 11)
        #expect(edited[Tax.self] == 1)
        #expect(reads == 1)
        #expect(original[Fare.self] == 8)
        #expect(priced[stop][Fare.self] == 8)
        #expect(reads == 3)
        #expect(graph[stop][Fare.self] == 4)
    }

    @Test func nilCanOverrideTheOutermostComputedEdgeValue() throws {
        var graph = AdjacencyList()
        let start = graph.addVertex()
        let end = graph.addVertex()
        let added = graph.addEdge(from: start, to: end)
        let edge = try #require(added)
        var reads = 0
        let priced = graph.withEdgeProperty(for: Tax.self) { _, _ in 3 }
            .withEdgeProperty(for: Discount.self) { _, _ in
                reads += 1
                return 5
            }
        var edited = priced[edge]
        edited[Discount.self] = nil
        #expect(edited[Discount.self] == nil)
        #expect(edited[Tax.self] == 3)
        edited[Discount.self] = 7
        #expect(edited[Discount.self] == 7)
        #expect(reads == 0)
        #expect(priced[edge][Discount.self] == 5)
    }

    @Test func aGraphWithoutStoredPropertiesUsesKeyDefaults() {
        struct Stop {}
        let line = LazyIncidenceGraph { (_: Stop) in [Stop]() }
        let view = line.withVertexProperty(for: Fare.self) { _, _ in 8 }
        #expect(view[Stop()][Fare.self] == 8)
        #expect(view[Stop()][Discount.self] == 1)
    }
}
