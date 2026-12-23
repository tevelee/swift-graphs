import Testing

@testable import Graphs

struct MapValuesTests {
    struct Module: Equatable { var version: Int }

    @Test func edgeValuesChangeTypeAndTheRestStays() {
        let kilometers = WeightedGraph<String, UInt>(vertices: ["Island"]) {
            ("SF", "LA", 600)
            ("SF", "LA", 650)
            ("LA", "SD", 200)
        }
        let hours = kilometers.mapEdgeValues { Double($0) / 100 }

        #expect(hours.vertices() == kilometers.vertices())
        #expect(hours.edges().map { hours[$0] } == [6, 6.5, 2])
        #expect(hours.incomingEdges(of: "SD").map { hours[$0] } == [2])
    }

    @Test func edgesKeepTheirDescriptors() {
        var kilometers = WeightedGraph<String, UInt>(edges: [("A", "B", 1), ("B", "C", 2), ("C", "D", 3)])
        let saved = kilometers.edges()
        kilometers.remove(edge: saved[0])
        var doubled = kilometers.mapEdgeValues { $0 * 2 }
        let added = doubled.addEdge(from: "A", to: "B", value: 10)

        #expect(doubled[saved[1]] == 4)
        #expect(!doubled.contains(edge: saved[0]))
        #expect(!saved.contains(added))
    }

    @Test func vertexValuesChangeTypeAndTheRestStays() {
        var modules = KeyedGraph<String, Module, String>()
        modules["App"] = Module(version: 1)
        modules["Core"] = Module(version: 4)
        let edge = modules.addEdge(from: "App", to: "Core", value: "build")
        let versions = modules.mapVertexValues(\.version)

        #expect(versions["App"] == 1)
        #expect(versions["Core"] == 4)
        #expect(versions.edges() == [edge])
        #expect(edge.map { versions[$0] } == "build")
        #expect(versions.incomingEdges(of: "Core") == [edge])
    }

    @Test func aThrownErrorReachesTheCaller() {
        struct TooFar: Error {}
        let roads = WeightedGraph<String, UInt>(edges: [("A", "B", 1)])

        #expect(throws: TooFar.self) { try roads.mapEdgeValues { _ -> Int in throw TooFar() } }
        #expect(throws: TooFar.self) { try roads.mapVertexValues { _ -> Int in throw TooFar() } }
    }
}
