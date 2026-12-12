#if !GRAPHS_USES_TRAITS || (GRAPHS_GRID_GRAPH && GRAPHS_PATHFINDING)
    import Graphs
    import Testing

    struct GridHeuristicTests {
        @Test func estimatesUseGridCoordinates() {
            let grid = GridGraph(width: 4, height: 5)
            let start = GridGraph.Vertex(x: 3, y: 0)
            let goal = GridGraph.Vertex(x: 0, y: 4)
            let steps = Heuristic<GridGraph, UInt>.manhattanDistance(to: goal)
            let straight = Heuristic<GridGraph, Double>.euclideanDistance(to: goal)

            #expect(steps.estimatedCost(start, grid) == 7)
            #expect(straight.estimatedCost(start, grid) == 5)
            #expect(steps.estimatedCost(goal, grid) == 0)
            #expect(straight.estimatedCost(goal, grid) == 0)
            #expect(straight.estimatedCost(.init(x: 1, y: 3), grid) == Double(2).squareRoot())
        }

        @Test func unitCostSearchOnFilteredGridFindsDetour() {
            let maze = GridGraph.cells(in: [".#.", "..."]) { $0 == "." }
            let start = GridGraph.Vertex(x: 0, y: 0)
            let goal = GridGraph.Vertex(x: 2, y: 0)
            let steps: UInt? = maze.shortestDistance(
                from: start,
                to: goal,
                using: .aStar(weight: .unit, heuristic: .manhattanDistance(to: goal))
            )
            #expect(steps == 4)
        }
    }
#endif
