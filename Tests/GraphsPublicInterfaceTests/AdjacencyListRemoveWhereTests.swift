import Graphs
import Testing

struct AdjacencyListRemoveWhereTests {
    private enum Minutes: EdgeProperty { static let defaultValue = 0 }
    private enum Name: VertexProperty { static let defaultValue = "" }
    private struct TooMany: Error {}

    /// Compares one call with removing the same elements one by one.
    private func check<Edges>(_ empty: AdjacencyListWithEdges<Edges>, sourceLocation: SourceLocation = #_sourceLocation) {
        typealias Roads = AdjacencyListWithEdges<Edges>
        var roads = empty
        let stops = (0 ..< 24).map { _ in roads.addVertex() }
        for (index, stop) in stops.enumerated() { roads[stop][Name.self] = "stop \(index)" }
        for index in 0 ..< 90 {
            // Includes parallel edges, loops and stops without edges.
            guard let edge = roads.addEdge(from: stops[index * 7 % 20], to: stops[index * index % 20]) else { continue }
            roads[edge][Minutes.self] = index % 10
        }
        let original = roads

        func expectSame(_ actual: Roads, _ expected: Roads) {
            #expect(Array(actual.edges()) == Array(expected.edges()), sourceLocation: sourceLocation)
            #expect(Array(actual.vertices()) == Array(expected.vertices()), sourceLocation: sourceLocation)
            #expect(actual.edgeCount == expected.edgeCount && actual.vertexCount == expected.vertexCount, sourceLocation: sourceLocation)
            for stop in stops {
                #expect(actual[stop][Name.self] == expected[stop][Name.self], sourceLocation: sourceLocation)
                #expect(Array(actual.outgoingEdges(of: stop)) == Array(expected.outgoingEdges(of: stop)), sourceLocation: sourceLocation)
                #expect(Array(actual.incomingEdges(of: stop)) == Array(expected.incomingEdges(of: stop)), sourceLocation: sourceLocation)
            }
            for edge in original.edges() {
                #expect(actual[edge][Minutes.self] == expected[edge][Minutes.self], sourceLocation: sourceLocation)
                #expect(actual.source(of: edge) == expected.source(of: edge), sourceLocation: sourceLocation)
                #expect(actual.destination(of: edge) == expected.destination(of: edge), sourceLocation: sourceLocation)
            }
        }

        for limit in [-1, 0, 4, 9] {
            var expected = original
            for edge in original.edges() where original[edge][Minutes.self] <= limit { expected.remove(edge: edge) }
            roads = original
            roads.removeEdges { _, road in road[Minutes.self] <= limit }
            expectSame(roads, expected)

            // The graph stays editable.
            let added = roads.addEdge(from: stops[1], to: stops[2])
            #expect(added == expected.addEdge(from: stops[1], to: stops[2]), sourceLocation: sourceLocation)
            expectSame(roads, expected)
        }

        for step in [30, 5, 2, 1] {
            let closed = Set(stride(from: 3, to: 24, by: step).map { stops[$0] })
            var expected = original
            for stop in stops where closed.contains(stop) { expected.remove(vertex: stop) }
            roads = original
            roads.removeVertices { stop, _ in closed.contains(stop) }
            #expect(Array(roads.edges()) == Array(expected.edges()), sourceLocation: sourceLocation)
            expectSame(roads, expected)
        }
        roads = original
        roads.removeVertices { _, stop in stop[Name.self].hasPrefix("stop") }
        #expect(roads.vertexCount == 0 && roads.edgeCount == 0, sourceLocation: sourceLocation)
    }

    @Test func orderedStoresMatchSeparateRemovals() {
        check(AdjacencyList())
        check(AdjacencyList.with(edges: .ordered()))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func specializedStoresMatchSeparateRemovals() {
            check(AdjacencyList.with(edges: .csr()))
            check(AdjacencyList.with(edges: .csr().indexed()))
            check(AdjacencyList.with(edges: .coo()))
            check(AdjacencyList.with(edges: .coo().indexed()))
            check(AdjacencyList.with(edges: .binary()))
        }
    #endif

    @Test func aFailedConditionKeepsTheGraph() {
        var roads = AdjacencyList()
        let home = roads.addVertex()
        let work = roads.addVertex()
        roads.addEdge(from: home, to: work)
        roads.addEdge(from: work, to: home)

        var visited = 0
        #expect(throws: TooMany.self) {
            try roads.removeEdges { _, _ in
                visited += 1
                if visited == 2 { throw TooMany() }
                return true
            }
        }
        #expect(throws: TooMany.self) {
            try roads.removeVertices { stop, _ in
                if stop == work { throw TooMany() }
                return true
            }
        }
        #expect(roads.edgeCount == 2 && roads.vertexCount == 2)
    }
}
