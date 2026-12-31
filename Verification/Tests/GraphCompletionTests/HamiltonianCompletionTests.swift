import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct HamiltonianCompletionTests {
    private func choices(on graph: String, after prefix: String = "") throws -> [String] {
        let source = "func test<G: \(graph)>(_ g: G) where G.VertexDescriptor == Int { _ = g.\(prefix)1️⃣ }"
        return try completions(in: source).filter { $0.module == "Graphs" }.map(\.name).sorted()
    }

    @Test func entryPoint() throws {
        #expect(try !choices(on: "IncidenceGraph").contains("hamiltonian"))
        for graph in ["IncidenceGraph & VertexListGraph", "BidirectionalGraph", "BidirectionalGraph & VertexListGraph"] {
            let entries = try choices(on: graph).filter { $0.lowercased().contains("hamilton") }
            #if TOURS_COMPLETIONS
                #expect(entries == ["hamiltonian"])
            #else
                #expect(entries.isEmpty)
            #endif
        }
    }

    #if TOURS_COMPLETIONS
        @Test func operations() throws {
            let routes = [
                "cycle()", "cycle(using:)", "path()", "path(from:)", "path(from:to:)",
                "path(from:to:using:)", "path(from:using:)", "path(using:)",
            ]
            let conditions = ["satisfiesDirac(using:)", "satisfiesOre(using:)"]
            let checks = [
                "hasCycle()", "hasCycle(using:)", "hasCycle(using:diracAlgorithm:oreAlgorithm:)",
                "hasPath()", "hasPath(using:)", "hasPath(using:diracAlgorithm:oreAlgorithm:)",
                "satisfiesDirac()", "satisfiesOre()",
            ]
            #expect(try choices(on: "IncidenceGraph & VertexListGraph", after: "hamiltonian.") == routes)
            #expect(try choices(on: "BidirectionalGraph", after: "hamiltonian.") == conditions)
            let both = try choices(on: "BidirectionalGraph & VertexListGraph", after: "hamiltonian.")
            #expect(both == (routes + conditions + checks).sorted())
        }
    #endif
}
