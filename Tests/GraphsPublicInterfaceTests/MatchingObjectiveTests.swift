#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    @Test func chooseAssignmentObjective() throws {
        let graph = WeightedGraph<String, UInt> {
            ("A", "X", 4)
            ("B", "X", 2)
        }
        let view = try #require(graph.bipartiteView())
        let amount = view.costFromBase(.value { $0 })
        let cheapest = view.maximumMatching(using: .hungarian(minimizing: amount))
        let highest = view.maximumMatching(using: .hungarian(maximizing: amount))
        #expect(cheapest.partner(of: "X") == "B")
        #expect(highest.partner(of: "X") == "A")
        #expect(view.maximumMatching(using: Hungarian.minimizing(amount)).partner(of: "X") == "B")
        #expect(view.maximumMatching(using: Hungarian.maximizing(amount)).partner(of: "X") == "A")
    }
#endif
