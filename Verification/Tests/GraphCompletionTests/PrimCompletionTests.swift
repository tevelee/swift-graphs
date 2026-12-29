#if FULL_COMPLETIONS
    import CompletionTesting
    import Graphs
    import Testing

    @Suite(.completion(imports: ["Graphs"], record: .never))
    struct PrimCompletionTests {
        @Test func primNeedsNoEdgeEquality() throws {
            let client = "func use<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: G) where G.VertexDescriptor: Hashable, G.Payload == Int"
            for operation in ["minimumSpanningTree", "minimumSpanningForest", "spanningTreeEdges"] {
                let menu = try completions(in: "\(client) { _ = graph.\(operation)(using: .1️⃣) }")
                let prim = menu.filter { $0.isStaticMethod && $0.baseName == "prim" }
                #expect(prim.map(\.name).sorted() == ["prim()", "prim(weight:)"])
                if operation != "minimumSpanningForest" {
                    let modifiers = try completions(in: "\(client) { _ = graph.\(operation)(using: .prim().1️⃣) }")
                    #expect(modifiers.contains { $0.baseName == "startingAt" })
                }
            }
            func use<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: G) where G.VertexDescriptor: Hashable, G.Payload == Int {
                _ = graph.minimumSpanningTree(using: .prim())
                _ = graph.minimumSpanningTree(using: .prim(weight: .unit))
                _ = graph.minimumSpanningForest(using: .prim())
                _ = graph.minimumSpanningForest(using: .prim(weight: .unit))
                _ = graph.spanningTreeEdges(using: .prim())
                _ = graph.spanningTreeEdges(using: .prim(weight: .unit))
            }
            use(WeightedGraph<Int, Int> { (0, 1, 2) })
        }
    }
#endif
