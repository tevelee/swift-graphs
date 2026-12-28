#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    @Test func hamiltonianPathExaminesItsStartBeforeItsSuccessors() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
        var backtracking: [Int] = []
        var heuristic: [Int] = []
        let first = graph.hamiltonian.path(using: .backtracking().observing(.vertexExamined) { backtracking.append($0) })
        let second = graph.hamiltonian.path(using: .heuristic().observing(.vertexExamined) { heuristic.append($0) })

        // Every start succeeds on the ring. Neither strategy has to backtrack.
        let firstPath = try #require(first)
        let secondPath = try #require(second)
        #expect(backtracking == firstPath.vertices)
        #expect(heuristic == secondPath.vertices)
    }

    @Test func heuristicHamiltonianPrefersLowerOutDegreeForStartsAndSuccessors() {
        // Only 2 has one outgoing edge. Every start admits a path, and
        // from 0 either successor works, so backtracking cannot hide the choice.
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 0), (1, 2), (2, 1)])
        let automatic = graph.hamiltonian.path(using: .heuristic(.degreeBased))
        let fixed = graph.hamiltonian.path(from: 0, using: .heuristic(.degreeBased))

        #expect(automatic?.vertices == [2, 1, 0])
        #expect(fixed?.vertices == [0, 2, 1])
    }
#endif
