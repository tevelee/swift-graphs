#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    @Test func hamiltonianPathExaminesItsStartBeforeItsSuccessors() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
        var backtracking: [Int] = []
        var heuristic: [Int] = []
        let first = graph.hamiltonianPath(using: .backtracking().observing(.vertexExamined) { backtracking.append($0) })
        let second = graph.hamiltonianPath(using: .heuristic().observing(.vertexExamined) { heuristic.append($0) })

        // Every start succeeds on the ring. Neither strategy has to backtrack.
        let firstPath = try #require(first)
        let secondPath = try #require(second)
        #expect(backtracking == firstPath.vertices)
        #expect(heuristic == secondPath.vertices)
    }
#endif
