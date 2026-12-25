import Testing

@testable import Graphs

struct InlineLookupTests {
    struct Flight: EdgeProtocol, Equatable {
        let source: String
        let destination: String
        let number: Int
    }

    let trains = InlineGraph(vertices: ["Depot"], edges: [("London", "Paris"), ("Paris", "Rome")])

    @Test func verticesAreFound() {
        #expect(trains.contains(vertex: "Depot"))
        #expect(trains.contains(vertex: "Rome"))
        #expect(!trains.contains(vertex: "Oslo"))
    }

    @Test func edgesAreFoundByTheirEndpoints() {
        #expect(trains.edge(from: "London", to: "Paris") == SimpleEdge(source: "London", destination: "Paris"))
        #expect(trains.edge(from: "Paris", to: "London") == nil)
        #expect(trains.edge(from: "Oslo", to: "London") == nil)
    }

    @Test func parallelEdgesAreFoundInOrder() {
        let morning = Flight(source: "A", destination: "B", number: 1)
        let evening = Flight(source: "A", destination: "B", number: 2)
        let other = Flight(source: "A", destination: "C", number: 3)
        let flights = InlineGraph(edges: [morning, other, evening])

        #expect(flights.edge(from: "A", to: "B") == morning)
        #expect(flights.edges(from: "A", to: "B") == [morning, evening])
        #expect(flights.edges(from: "B", to: "A").isEmpty)
        #expect(flights.contains(edge: evening))
        #expect(!flights.contains(edge: Flight(source: "A", destination: "B", number: 9)))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test func anInlineGraphHasAComplement() {
            let missing = trains.complement()

            #expect(missing.outgoingEdges(of: "London").compactMap { missing.destination(of: $0) } == ["Depot", "Rome"])
        }

        @Test func aVertexOutsideTheGraphHasNoEdgesInItsComplement() {
            let missing = trains.complement()
            #expect(Array(missing.outgoingEdges(of: "Atlantis")).isEmpty)
            #expect(missing.outDegree(of: "Atlantis") == 0)
            #expect(missing.shortestPath(from: "Atlantis", to: "Rome", using: .bfs()) == nil)

            // A filter can hide a vertex that the base graph still holds.
            let open = trains.filterVertices { $0 != "London" }.complement()
            #expect(Array(open.outgoingEdges(of: "London")).isEmpty)
            #expect(!open.edges().contains { $0.source == "London" || $0.destination == "London" })
        }
    #endif

    @Test func adjacencyListsFindEdgesByTheirEndpoints() {
        var graph = AdjacencyList()
        let home = graph.addVertex()
        let park = graph.addVertex()
        let path = graph.addEdge(from: home, to: park)
        let road = graph.addEdge(from: home, to: park)

        #expect(path != nil && graph.edge(from: home, to: park) == path)
        #expect(graph.edges(from: home, to: park) == [path, road].compactMap { $0 })
        #expect(graph.edge(from: park, to: home) == nil)
        #expect(graph.reversed().edges(from: park, to: home).count == 2)
    }
}
