import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct DirectRouteStrategyCompletionTests {
    @Test func savingTiesRequiresAListingButCountingDoesNot() throws {
        for extra in ["", " & VertexListGraph"] {
            let client = "func test<G: IncidenceGraph\(extra)>(_ graph: G) where G.VertexDescriptor: Hashable"
            let search = "BreadthFirstSearch<G>()"
            let counts = try completions(in: "\(client) { _ = \(search).1️⃣ }")
            #expect(counts.filter { $0.name == "shortestPathCount(from:to:in:)" }.count == 1)
            #expect(counts.filter { $0.name == "shortestPathCount(from:to:as:in:)" }.count == 1)
            let ties = try completions(in: "\(client) { _ = \(search).recordingAllPredecessors().1️⃣ }")
            #expect(ties.filter { $0.name == "shortestPaths(from:in:)" }.count == (extra.isEmpty ? 0 : 1))
        }
    }
}
