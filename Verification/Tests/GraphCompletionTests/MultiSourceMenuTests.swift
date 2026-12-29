import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct MultiSourceMenuTests {
    @Test func aStrategyNeedsHashableVerticesButAMapDoesNot() throws {
        func queries(_ constraint: String) throws -> [String] {
            let code = """
                func check<G: IncidenceGraph>(_ graph: G, starts: [G.VertexDescriptor]) \(constraint) {
                    _ = graph.fromAnyOf(starts).1️⃣
                }
                """
            let choices = try completions(in: code)
            return choices.filter { $0.module == "Graphs" }.map(\.name).sorted()
        }

        let all = "shortestDistances(storingIn:)"
        let point = "shortestDistance(to:storingIn:)"
        let goal = "shortestDistance(until:storingIn:)"
        #expect(try queries("") == [goal, all])
        #expect(try queries("where G.VertexDescriptor: Equatable") == [point, goal, all])
        let hashable = try queries("where G.VertexDescriptor: Hashable")
        #expect(hashable.filter { $0 == goal }.count == 1)
        #expect(hashable.contains("search(using:)"))
        #expect(hashable.contains("shortestPath(to:using:)"))
        #expect(hashable.contains("shortestDistances(storingIn:using:)"))
    }
}
