#if !GRAPHS_USES_TRAITS || (GRAPHS_PATHFINDING && GRAPHS_GRID_GRAPH)
    import Graphs
    import Testing
    @Test func anyAngleRoutesRespectBlockedCorners() throws {
        let grid = GridGraph(width: 5, height: 4, allowedDirections: .all)
        let start = GridGraph.Vertex(x: 0, y: 0)
        let end = GridGraph.Vertex(x: 4, y: 3)
        var visits: [GridGraph.Vertex] = []
        let direct = try #require(grid.waypoints(from: start, to: end, using: .thetaStar().observing(.vertexExamined) { visits.append($0) }))
        #expect(visits.first == start)
        #expect(direct == [start, end])
        let wall = GridGraph.Vertex(x: 1, y: 0)
        let detour = try #require(grid.waypoints(from: start, to: end, using: .thetaStar(blocked: [wall])))
        #expect(detour.count > 2)
        #expect(detour.first == start && detour.last == end)
        #expect(!detour.contains(wall))
        #expect(grid.waypoints(from: start, to: end, using: .thetaStar(blocked: [wall, .init(x: 0, y: 1)])) == nil)
        #expect(grid.waypoints(from: start, to: start, using: .thetaStar()) == [start])
        #expect(grid.waypoints(from: end, to: end, using: .thetaStar(blocked: [end])) == nil)
    }
#endif
