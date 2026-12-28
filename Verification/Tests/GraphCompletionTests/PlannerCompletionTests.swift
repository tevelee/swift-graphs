#if FULL_COMPLETIONS
    import CompletionTesting
    import Testing

    @Suite(.completion(imports: ["Graphs"], record: .never))
    struct PlannerCompletionTests {
        @Test func choosingTheMovableEndpoint() throws {
            let code = "func run(_ graph: WeightedGraph<Int, UInt>) { _ = graph.planner(from: 0, to: 1, using: .1️⃣) }"
            let menu = try completions(in: code).filter { $0.module == "Graphs" }
            for (factory, move) in [("dStarLite", "moveStart(to:)"), ("lpaStar", "moveGoal(to:)")] {
                for labels in ["()", "(weight:)"] {
                    let choice = try #require(menu.first { $0.name == factory + labels })
                    let summary = choice.documentation ?? ""
                    #expect(summary.contains(move))
                    #expect(summary.contains("incoming"))
                }
            }
        }

        @Test func outgoingRows() throws {
            let code = "func run(_ graph: InlineGraph<Int, SimpleEdge<Int>>) { _ = graph.1️⃣ }"
            let menu = try completions(in: code)
            let planner = try #require(menu.first { $0.name == "planner(from:to:using:)" })
            #expect(planner.documentation?.contains("indexingIncomingEdges()") == true)
        }
    }
#endif
