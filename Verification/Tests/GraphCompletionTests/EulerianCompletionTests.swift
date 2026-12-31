import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct EulerianCompletionTests {
    private func choices(on graph: String) throws -> [String] {
        let source = "func test<G: \(graph)>(_ g: G) where G.VertexDescriptor == Int { _ = g.1️⃣ }"
        return try completions(in: source).filter { $0.module == "Graphs" && $0.name.lowercased().contains("eulerian") }.map(\.name).sorted()
    }

    @Test func requiresBothCapabilities() throws {
        for graph in ["IncidenceGraph & VertexListGraph", "BidirectionalGraph"] {
            #expect(try choices(on: graph).isEmpty)
        }
    }

    @Test func operations() throws {
        let members = try choices(on: "BidirectionalGraph & VertexListGraph")
        let decisions = ["hasEulerianCycle()", "hasEulerianCycle(using:)", "hasEulerianPath()", "hasEulerianPath(using:)"]
        #if TOURS_COMPLETIONS
            let routes = ["eulerianCycle()", "eulerianCycle(using:)", "eulerianPath()", "eulerianPath(using:)"]
            #expect(members == (decisions + routes).sorted())
        #else
            #expect(members == decisions)
        #endif
    }
}
