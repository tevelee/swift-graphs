import Graphs
import Testing

struct VertexValueTests {
    private enum Label: VertexProperty { static let defaultValue = "" }

    private func values<G: VertexValuedGraph & VertexListGraph>(_ graph: G) -> [G.VertexPayload] {
        graph.vertices().map(graph.storedValue(of:))
    }

    @Test func aViewKeepsOptionalValuesAndItsOwnVertexOrder() {
        var stops = KeyedGraph<String, String?, UInt>()
        stops["A"] = "Depot"
        stops["B"] = .some(nil)
        stops["C"] = "Bypass"
        stops.addEdge(from: "A", to: "B", value: 7)

        let view = stops.induced(by: ["B", "A"]).reversed().memoized()
        stops["A"] = "Renamed"
        #expect(values(view) == [nil, "Depot"])
        #expect(view.storedValue(of: "A") == "Depot")
        #expect(stops.storedValue(of: "A") == "Renamed")
        #expect(stops["B"] == .some(nil))
        #expect(stops["missing"] == nil)
    }

    @Test func readingAStoredValueDoesNotComputeNamedProperties() {
        var stops = KeyedGraph<Int, String, NoValue>()
        stops[0] = "Depot"
        stops[1] = "Bypass"
        var reads = 0
        let view = stops.filterVertices { $0 == 0 }.withVertexProperty(for: Label.self) { vertex, graph in
            reads += 1
            return graph.storedValue(of: vertex).uppercased()
        }
        #expect(values(view) == ["Depot"])
        #expect(reads == 0)
        #expect(view[0][Label.self] == "DEPOT")
        #expect(reads == 1)
    }

    @Test func validatedViewsReadStoredValuesThroughBothComputedProperties() throws {
        enum Fare: EdgeProperty { static let defaultValue = 0 }

        var stops = KeyedGraph<Int, String?, UInt>()
        stops[0] = "Depot"
        stops[1] = .some(nil)
        stops.addEdge(from: 0, to: 1, value: 7)
        let routes =
            stops
            .withVertexProperty(for: Label.self) { _, _ in "Station" }
            .withEdgeProperty(for: Fare.self) { _, _ in 3 }
        let sides = try #require(routes.bipartiteView())
        #expect(sides.storedValue(of: 0) == "Depot")
        #expect(sides.storedValue(of: 1) == nil)

        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            let dag = try #require(sides.acyclicView())
            #expect(values(dag) == ["Depot", nil])
        #endif
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test func expandedVerticesShareTheValueAtTheirLocation() {
            var rooms = KeyedGraph<Int, String, NoValue>()
            rooms[0] = "Hall"
            let maze = rooms.expanded(initialState: false) { key, _ in key }
            #expect(maze.storedValue(of: maze.start(at: 0)) == "Hall")
            #expect(maze.storedValue(of: .init(vertex: 0, state: true)) == "Hall")
            #expect(values(rooms.complement()) == ["Hall"])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
        private struct Stations: VertexValuedGraph, VertexListGraph, EdgeListGraph, IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            func vertices() -> [Int] { [0, 1] }
            func storedValue(of vertex: Int) -> String { vertex == 0 ? "Depot" : "Port" }
            func edges() -> [SimpleEdge<Int>] { [.init(source: 0, destination: 1)] }
            func outgoingEdges(of vertex: Int) -> [SimpleEdge<Int>] { vertex == 0 ? edges() : [] }
            func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
            func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
        }

        @Test func anExternalConformanceSuppliesValuesToTheFormatter() throws {
            let formatter = GraphFormatter()
            let data = try formatter.format(Stations().filterVertices { $0 == 1 }, using: .json())
            var copy = KeyedGraph<Int, String, NoValue>()
            try formatter.read(data, using: .json(), into: &copy)
            #expect(values(copy) == ["Port"])
        }
    #endif
}
