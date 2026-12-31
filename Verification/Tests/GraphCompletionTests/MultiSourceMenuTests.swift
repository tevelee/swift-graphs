import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct MultiSourceMenuTests {
    @Test func hopCountDefaultsDependOnVertexCapabilities() throws {
        func queries(_ constraint: String) throws -> [String] {
            let code = """
                func check<G: IncidenceGraph>(_ graph: G, starts: [G.VertexDescriptor]) \(constraint) {
                    _ = graph.1️⃣
                }
                """
            let choices = try completions(in: code)
            return choices.filter { $0.module == "Graphs" && !$0.baseName.hasPrefix("unweighted") && $0.name.contains("(fromAnyOf:") }.map(\.name).sorted()
        }

        let all = "shortestDistances(fromAnyOf:storingIn:)"
        let point = "shortestDistance(fromAnyOf:to:storingIn:)"
        let goal = "shortestDistance(fromAnyOf:until:storingIn:)"
        let strategies = [
            "search(fromAnyOf:using:)", "shortestDistance(fromAnyOf:to:using:)", "shortestDistance(fromAnyOf:until:using:)",
            "shortestDistances(fromAnyOf:storingIn:using:)", "shortestDistances(fromAnyOf:storingIn:using:)",
            "shortestDistances(fromAnyOf:storingIn:using:)", "shortestDistances(fromAnyOf:using:)",
            "shortestPath(fromAnyOf:to:using:)", "shortestPath(fromAnyOf:until:using:)",
        ]
        let opaque = try queries("")
        #expect(opaque == (strategies + [goal, all, all]).sorted())
        let equatable = try queries("where G.VertexDescriptor: Equatable")
        #expect(equatable == (strategies + [point, point, goal, all, all]).sorted())
        let hashable = try queries("where G.VertexDescriptor: Hashable")
        #expect(hashable.filter { $0 == goal }.count == 1)
        #expect(hashable.contains("shortestDistance(fromAnyOf:until:)"))
        #expect(hashable.contains("shortestPath(fromAnyOf:to:using:)"))
        #expect(hashable.contains("shortestDistances(fromAnyOf:storingIn:using:)"))
    }
}
