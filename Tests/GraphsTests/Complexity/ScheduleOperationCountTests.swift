#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct ScheduleOperationCountTests {
        @Test(arguments: [0, 12, 24, 48, 96])
        func unconstrainedTripDoesNotExpandLaterArrivals(limit: Int) {
            let graph = CountedGraph(vertices: 50, arcs: (0 ..< 49).map { ($0, $0 + 1) })
            let routes = graph.agentSchedules(for: [(0, 48)], using: .conflictBasedSearch(maximumSteps: limit))
            #expect(routes == (limit < 48 ? nil : [Array(0 ... 48)]))
            let steps = min(48, limit)
            #expect(graph.rows == Array(0 ..< steps))
            // One destination lookup per move during search and at most one during reconstruction.
            #expect(graph.destinations.count <= 2 * steps)
        }
    }
#endif
