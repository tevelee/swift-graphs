#if CORE_COMPLETIONS
    import CompletionTesting
    import Testing

    @Suite(.completion(imports: ["Graphs"], record: .never))
    struct StrategyGuidanceTests {
        @Test func strategyGuidanceWithoutBuiltInFactories() throws {
            let menu = try completions(in: "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.1️⃣ }")
            let components = try completions(in: "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.components.1️⃣ }")
            for (query, trait, factory) in [
                ("acyclicView(using:)", "Connectivity", ".kahn()"),
                ("articulationPoints(using:)", "Connectivity", ".tarjan()"),
                ("weak(using:)", "Connectivity", ".dfs()"),
                ("dominatorForest(from:using:)", "Connectivity", ".iterative()"),
                ("dominatorTree(from:using:)", "Connectivity", ".iterative()"),
                ("longestPath(from:to:using:)", "Connectivity", ".dag(weight:)"),
                ("strong(using:)", "Connectivity", ".tarjan()"),
                ("topologicalSort(using:)", "Connectivity", ".kahn()"),
                ("allPaths(from:to:using:)", "Pathfinding", ".dfs()"),
                ("kShortestPaths(from:to:k:using:)", "Pathfinding", ".yen(weight:)"),
                ("shortestRoute(from:to:visiting:using:)", "Pathfinding", ".heldKarp(using:)"),
                ("shortestRoute(from:visiting:using:)", "Pathfinding", ".heldKarp(using:)"),
                ("isPlanar(using:)", "Planarity", ".leftRight()"),
                ("planarDrawing(using:)", "Planarity", ".chrobakPayne()"),
                ("planarEmbedding(using:)", "Planarity", ".leftRight()"),
            ] {
                let choices = query == "weak(using:)" || query == "strong(using:)" ? components : menu
                let item = try #require(choices.first { $0.module == "Graphs" && $0.name == query })
                let summary = item.documentation ?? ""
                #expect(summary.contains(trait) && summary.contains(factory), "\(query) should point to \(trait) and \(factory)")
            }
        }
    }
#endif
