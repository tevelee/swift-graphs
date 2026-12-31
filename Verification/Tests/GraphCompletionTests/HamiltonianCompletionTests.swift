import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct HamiltonianCompletionTests {
    private func choices(on graph: String) throws -> [String] {
        let source = "func test<G: \(graph)>(_ g: G) where G.VertexDescriptor == Int { _ = g.1️⃣ }"
        return try completions(in: source).filter {
            $0.module == "Graphs" && ($0.name.lowercased().contains("hamiltonian") || $0.name.hasPrefix("satisfiesDirac") || $0.name.hasPrefix("satisfiesOre"))
        }.map(\.name).sorted()
    }

    @Test func entryPoint() throws {
        #expect(try choices(on: "IncidenceGraph").isEmpty)
        #if !TOURS_COMPLETIONS
            #expect(try choices(on: "BidirectionalGraph & VertexListGraph").isEmpty)
        #endif
    }

    #if TOURS_COMPLETIONS
        @Test func operations() throws {
            let routes = [
                "hamiltonianCycle()", "hamiltonianCycle(using:)", "hamiltonianPath()", "hamiltonianPath(from:)", "hamiltonianPath(from:to:)",
                "hamiltonianPath(from:to:using:)", "hamiltonianPath(from:using:)", "hamiltonianPath(using:)",
            ]
            let conditions = ["satisfiesDirac(using:)", "satisfiesOre(using:)"]
            let checks = [
                "hasHamiltonianCycle()", "hasHamiltonianCycle(using:)", "hasHamiltonianCycle(using:diracAlgorithm:oreAlgorithm:)",
                "hasHamiltonianPath()", "hasHamiltonianPath(using:)", "hasHamiltonianPath(using:diracAlgorithm:oreAlgorithm:)",
                "satisfiesDirac()", "satisfiesOre()",
            ]
            #expect(try choices(on: "IncidenceGraph & VertexListGraph") == routes)
            #expect(try choices(on: "BidirectionalGraph") == conditions)
            let both = try choices(on: "BidirectionalGraph & VertexListGraph")
            #expect(both == (routes + conditions + checks).sorted())
        }
    #endif
}
