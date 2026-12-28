import CompletionTesting
import Graphs
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct OrderingCompletionTests {
    #if FULL_COMPLETIONS
        @Test func outgoingOrdering() throws {
            let declaration = "func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
            func choices(_ query: String) throws -> Set<String> {
                let source = "\(declaration) { _ = graph.\(query) }"
                return try Set(completions(in: source).filter(\.isStaticMethod).map(\.name))
            }
            let strategies = try choices("coloring(using: .1️⃣)")
            #expect(strategies.contains("sequential(orderUsing:)"))
            let orders = try choices("vertexOrder(using: .1️⃣)")
            #expect(orders == ["sorted(by:)", "smallestLastVertex()", "reverseCuthillMcKee()", "largestDegreeFirst()"])
            #expect(try choices("coloring(using: .greedy().ordered(using: .1️⃣))") == orders)
            #expect(try choices("coloring(using: .sequential(orderUsing: .1️⃣))") == orders)

            func use<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
                _ = graph.vertexOrder()
                _ = graph.coloring(using: .greedy().ordered { _, _ in false })
                _ = graph.coloring(using: .greedy().ordered(using: .largestDegreeFirst()))
                _ = graph.coloring(using: .sequential(orderUsing: .smallestLastVertex()))
                _ = graph.vertexOrder(using: .reverseCuthillMcKee())
                _ = graph.vertexOrder(using: .sorted { _, _ in false })
            }
            use(InlineGraph(edges: [(0, 1), (1, 0)]))
        }
    #endif
}
