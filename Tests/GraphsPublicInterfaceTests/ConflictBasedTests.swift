#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func agentsCannotSwapOrDisappearAtTheirGoals() throws {
        let square = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (2, 3), (3, 0), (0, 3), (3, 2), (2, 1)])
        let trip = [(from: 0, to: 1), (from: 1, to: 0)]
        let routes = try #require(square.agentSchedules(for: trip, using: .conflictBasedSearch(maximumSteps: 3)))
        #expect(routes.map { $0.count - 1 }.sorted() == [1, 3])
        #expect(square.agentSchedules(for: trip, using: .conflictBasedSearch(maximumSteps: 2)) == nil)
        let corridor = InlineGraph(edges: [(0, 1), (1, 2), (3, 1), (1, 4)])
        let waiting = try #require(corridor.agentSchedules(for: [(0, 2), (3, 4)], using: .conflictBasedSearch(maximumSteps: 3)))
        #expect(waiting.map(\.count).sorted() == [3, 4])
        #expect(corridor.agentSchedules(for: [(0, 1), (3, 2)], using: .conflictBasedSearch(maximumSteps: 2)) == [[0, 0, 1], [3, 1, 2]])
        #expect(corridor.agentSchedules(for: [(0, 1), (3, 1)], using: .conflictBasedSearch(maximumSteps: 3)) == nil)
        #expect(corridor.agentSchedules(for: [(0, 0)], using: .conflictBasedSearch(maximumSteps: 0)) == [[0]])
        #expect(corridor.agentSchedules(for: [], using: .conflictBasedSearch(maximumSteps: 0))?.isEmpty == true)
    }
#endif
