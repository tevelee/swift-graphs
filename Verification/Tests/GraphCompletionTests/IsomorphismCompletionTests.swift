import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct IsomorphismCompletionTests {
    @Test func comparingOutgoingRowsRequiresACompleteVertexList() throws {
        for (graph, listed) in [("IncidenceGraph", false), ("IncidenceGraph & VertexListGraph", true)] {
            let client = "func test<G: \(graph)>(_ g: G) where G.VertexDescriptor: Hashable"
            let menu = try completions(in: "\(client) { _ = g.1️⃣ }")
            #if ISOMORPHISM_COMPLETIONS
                let enabled = listed
            #else
                let enabled = false
            #endif
            for operation in ["isIsomorphic", "findIsomorphism"] {
                let methods = menu.filter { $0.module == "Graphs" && $0.baseName == operation }.map(\.name).sorted()
                #expect(methods == (enabled ? ["\(operation)(to:)", "\(operation)(to:using:)"] : []))
                let choices = try completions(in: "\(client) { _ = g.\(operation)(to: g, using: .1️⃣) }")
                let factories = choices.filter(\.isStaticMethod).map(\.baseName)
                #expect(Set(factories) == (enabled ? ["vf2", "weisfeilerLehman", "enhancedWeisfeilerLehman"] : []))
            }
        }
    }
}
