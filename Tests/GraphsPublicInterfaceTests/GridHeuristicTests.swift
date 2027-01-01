#if !GRAPHS_USES_TRAITS || (GRAPHS_GRID_GRAPH && GRAPHS_PATHFINDING)
    import Graphs
    import Testing

    struct GridHeuristicTests {
        private typealias Roads = WeightedGraph<GridGraph.Vertex, UInt>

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

        @Test func gridVerticesCanSpanTheFullCoordinateRange() {
            let start = GridGraph.Vertex(x: .min, y: 0)
            let goal = GridGraph.Vertex(x: .max, y: 0)
            let roads = Roads(edges: [(start, goal, UInt.max)])
            let steps = Heuristic<Roads, UInt>.manhattanDistance(to: goal)
            let straight = Heuristic<Roads, Double>.euclideanDistance(to: start)

            #expect(steps.estimatedCost(start, roads) == UInt.max)
            #expect(straight.estimatedCost(goal, roads) == Double(UInt.max))
            let cost = roads.shortestDistance(from: start, to: goal, using: .aStar(weight: .value, heuristic: steps))
            #expect(cost == UInt.max)
        }

        @Test func manhattanDistanceCapsOnlyAnUnrepresentableSum() {
            let start = GridGraph.Vertex(x: .min, y: .min)
            let goal = GridGraph.Vertex(x: 0, y: 0)
            let neighbor = GridGraph.Vertex(x: -1, y: -1)
            let roads = Roads(edges: [(start, goal, UInt.max), (start, neighbor, UInt.max - 1)])
            typealias Estimate = Heuristic<Roads, UInt>

            #expect(Estimate.manhattanDistance(to: goal).estimatedCost(start, roads) == UInt.max)
            #expect(Estimate.manhattanDistance(to: neighbor).estimatedCost(start, roads) == UInt.max - 1)
        }

        @Test func adjacentLargeCoordinatesStayOneStepApart() {
            let start = GridGraph.Vertex(x: .max - 1, y: .min)
            let goal = GridGraph.Vertex(x: .max, y: .min)
            let roads = Roads(edges: [(start, goal, 1)])
            let straight = Heuristic<Roads, Double>.euclideanDistance(to: goal)

            #expect(straight.estimatedCost(start, roads) == 1)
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
