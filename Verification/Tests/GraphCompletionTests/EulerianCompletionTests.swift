import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct EulerianCompletionTests {
    private func choices(on graph: String, after prefix: String = "") throws -> [String] {
        let source = "func test<G: \(graph)>(_ g: G) where G.VertexDescriptor == Int { _ = g.\(prefix)1️⃣ }"
        return try completions(in: source).filter { $0.module == "Graphs" }.map(\.name).sorted()
    }

    @Test func entryPoint() throws {
        for graph in ["IncidenceGraph & VertexListGraph", "BidirectionalGraph"] {
            #expect(try !choices(on: graph).contains("eulerian"))
        }
        let members = try choices(on: "BidirectionalGraph & VertexListGraph")
        #expect(members.filter { $0.lowercased().contains("eulerian") } == ["eulerian"])
    }

    @Test func operations() throws {
        let members = try choices(on: "BidirectionalGraph & VertexListGraph", after: "eulerian.")
        let decisions = ["hasCycle()", "hasCycle(using:)", "hasPath()", "hasPath(using:)"]
        #if TOURS_COMPLETIONS
            let routes = ["cycle()", "cycle(using:)", "path()", "path(using:)"]
            #expect(members == (decisions + routes).sorted())
        #else
            #expect(members == decisions)
        #endif
    }
}
