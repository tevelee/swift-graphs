#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    @Test func hamiltonianOrderChangesTheFirstSolution() {
        let g = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (1, 0), (2, 1)])
        let path = g.hamiltonianPath(from: 0, using: .backtracking().orderingCandidates(by: .degreeBased))
        #expect(path?.vertices == [0, 2, 1])
        #expect(g.hamiltonianPath(from: 0, using: .backtracking().orderingCandidates(by: <))?.vertices == [0, 1, 2])
        #expect(g.hamiltonianCycle(using: .backtracking().orderingCandidates(by: .random)) != nil)
        #expect(g.hamiltonianCycle(using: .backtracking().orderingCandidates(by: >)) != nil)
    }
#endif
