import Testing

@testable import Graphs

struct RemoveWhereTests {
    struct TooMany: Error {}

    private func roads() -> WeightedGraph<String, UInt> {
        WeightedGraph(edges: [("SF", "LA", 380), ("SF", "LA", 600), ("LA", "SD", 120), ("SD", "SF", 500), ("SD", "SD", 700)])
    }

    private func text(_ graph: WeightedGraph<String, UInt>) -> [String] {
        graph.edges().map { "\($0.source)-\($0.destination) \(graph[$0])" }
    }

    @Test func edgesWithoutValuesCanBeRemovedByDescriptor() {
        var graph = KeyedGraph<String, NoValue, NoValue>()
        let first = graph.addEdge(from: "App", to: "Core")
        let second = graph.addEdge(from: "App", to: "Core")
        let loop = graph.addEdge(from: "App", to: "App")
        let last = graph.addEdge(from: "App", to: "UI")

        graph.removeEdges { $0 == first || $0.source == $0.destination }

        #expect(!graph.contains(edge: first) && !graph.contains(edge: loop))
        #expect(Array(graph.outgoingEdges(of: "App")) == [second, last])
        #expect(Array(graph.incomingEdges(of: "Core")) == [second])
        #expect(graph.incomingEdges(of: "App").isEmpty)
        #expect(Array(graph.vertices()) == ["App", "Core", "UI"])
    }

    @Test func throwingDescriptorPredicateLeavesEdgesAndVertexValuesIntact() {
        var modules = KeyedGraph<String, Int, NoValue>()
        modules["App"] = 1
        modules["Core"] = 2
        modules.addEdge(from: "App", to: "Core")
        modules.addEdge(from: "App", to: "App")
        let original = modules
        #expect(throws: TooMany.self) {
            try modules.removeEdges { edge in
                if edge.destination == "App" { throw TooMany() }
                return true
            }
        }
        #expect(modules == original)
        modules.removeEdges { edge, _ in edge.destination == "Core" }
        #expect(modules.edgeCount == 1 && modules["Core"] == 2)
    }

    @Test func edgesAreRemovedByTheirValue() {
        var graph = roads()
        graph.removeEdges { _, distance in distance > 450 }

        #expect(text(graph) == ["SF-LA 380", "LA-SD 120"])
        #expect(graph.edgeCount == 2)
        #expect(Array(graph.vertices()) == ["SF", "LA", "SD"])
        #expect(graph.incomingEdges(of: "LA").map { graph[$0] } == [380])
        #expect(graph.incomingEdges(of: "SF").isEmpty)
        #expect(graph.incomingEdges(of: "SD").map { graph[$0] } == [120])
    }

    @Test func edgesAreRemovedByTheirEndpoints() {
        var graph = roads()
        graph.removeEdges { edge, _ in edge.source == edge.destination }

        #expect(text(graph) == ["SF-LA 380", "SF-LA 600", "LA-SD 120", "SD-SF 500"])
    }

    @Test func removingVerticesRemovesTheirEdges() {
        var graph = roads()
        graph.removeVertices { $0 == "SF" }

        #expect(Array(graph.vertices()) == ["LA", "SD"])
        #expect(text(graph) == ["LA-SD 120", "SD-SD 700"])
        #expect(graph.incomingEdges(of: "SD").map { graph[$0] } == [120, 700])
    }

    @Test func verticesAreRemovedByTheirValue() {
        var modules = KeyedGraph<String, Int, String>()
        modules["App"] = 1
        modules["Core"] = 4
        modules["UI"] = 2
        modules.addEdge(from: "App", to: "Core", value: "build")
        modules.addEdge(from: "App", to: "UI", value: "link")
        modules.removeVertices { _, version in version > 3 }

        #expect(Array(modules.vertices()) == ["App", "UI"])
        #expect(modules.edges().map { modules[$0] } == ["link"])
    }

    @Test func anErrorLeavesTheGraphAlone() {
        var graph = roads()
        var checked = 0
        func failOnThird(_: some Any) throws -> Bool {
            checked += 1
            if checked == 3 { throw TooMany() }
            return true
        }

        #expect(throws: TooMany.self) { try graph.removeEdges { edge, _ in try failOnThird(edge) } }
        checked = 0
        #expect(throws: TooMany.self) { try graph.removeVertices { try failOnThird($0) } }
        #expect(text(graph) == text(roads()))
        #expect(graph.vertexCount == 3)
    }

    @Test func inlineGraphsRemoveEdgesAndVertices() {
        var trains = InlineGraph(edges: [("A", "B"), ("A", "C"), ("B", "C"), ("C", "A"), ("D", "D")])
        trains.removeEdges { $0.destination == "C" }
        #expect(trains.edges().map { "\($0.source)\($0.destination)" } == ["AB", "CA", "DD"])

        trains.removeVertices { $0 == "A" || $0 == "D" }
        #expect(Array(trains.vertices()) == ["B", "C"])
        #expect(trains.edges().isEmpty)
    }

    @Test func removalMatchesRebuildingTheGraph() {
        var random = SystemRandomNumberGenerator()
        for _ in 0 ..< 50 {
            let edges = (0 ..< 40).map { _ in
                (Int.random(in: 0 ..< 8, using: &random), Int.random(in: 0 ..< 8, using: &random), Int.random(in: 0 ..< 10, using: &random))
            }
            let limit = Int.random(in: 0 ... 10, using: &random)
            let gone = Set((0 ..< 3).map { _ in Int.random(in: 0 ..< 8, using: &random) })
            var graph = WeightedGraph(vertices: Array(0 ..< 8), edges: edges)
            graph.removeEdges { _, value in value >= limit }
            graph.removeVertices { gone.contains($0) }
            let rebuilt = WeightedGraph(
                vertices: (0 ..< 8).filter { !gone.contains($0) },
                edges: edges.filter { $0.2 < limit && !gone.contains($0.0) && !gone.contains($0.1) }
            )

            #expect(graph.vertices() == rebuilt.vertices())
            for vertex in 0 ..< 8 {
                #expect(graph.outgoingEdges(of: vertex).map { graph[$0] } == rebuilt.outgoingEdges(of: vertex).map { rebuilt[$0] })
                #expect(graph.incomingEdges(of: vertex).map { graph[$0] } == rebuilt.incomingEdges(of: vertex).map { rebuilt[$0] })
            }
            #expect(graph.edgeCount == rebuilt.edgeCount)
        }
    }
}
