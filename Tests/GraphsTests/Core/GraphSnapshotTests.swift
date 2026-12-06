import Graphs
import Testing

struct GraphSnapshotTests {
    @Test func expandsEachReachableVertexOnceAndKeepsEveryEdgeInOrder() {
        var wiring = ["A": ["A", "B", "B"], "B": ["A"], "C": ["D"]]
        var reads: [String: Int] = [:]
        let graph = LazyIncidenceGraph { (vertex: String) in
            reads[vertex, default: 0] += 1
            return wiring[vertex, default: []]
        }
        let snapshot = graph.snapshot(reachableFrom: ["A", "alone", "A"])

        wiring = [:]
        #expect(Array(snapshot.vertices()) == ["A", "alone", "B"])
        #expect(Array(snapshot.successors(of: "A")) == ["A", "B", "B"])
        #expect(Array(snapshot.successors(of: "B")) == ["A"])
        #expect(snapshot.outgoingEdges(of: "alone").isEmpty)
        #expect(snapshot.vertexCount == 3)
        #expect(snapshot.edgeCount == 4)
        #expect(Array(snapshot.edges()).map(\.destination) == ["A", "B", "B", "A"])
        #expect(reads == ["A": 1, "B": 1, "alone": 1])
    }

    @Test func snapshotOfReversedGraphKeepsOpaqueDescriptorsAndTheirViewedEndpoints() throws {
        var graph = AdjacencyList()
        let start = graph.addVertex()
        let end = graph.addVertex()
        let isolated = graph.addVertex()
        let inserted = graph.addEdge(from: start, to: end)
        let edge = try #require(inserted)
        let snapshot = graph.reversed().snapshot()

        #expect(snapshot.outgoingEdges(of: end) == [edge])
        #expect(snapshot.source(of: edge) == end)
        #expect(snapshot.destination(of: edge) == start)
        #expect(snapshot.outDegree(of: isolated) == 0)
        #expect(Set(snapshot.vertices()) == [start, end, isolated])
    }

    @Test func emptyRootsDoNotReadEdges() {
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            Issue.record("Unexpected query for \(vertex)")
            return []
        }
        let snapshot = graph.snapshot(reachableFrom: [])
        #expect(snapshot.vertexCount == 0)
        #expect(snapshot.edgeCount == 0)
    }
}
