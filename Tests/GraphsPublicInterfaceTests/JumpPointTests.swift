#if !GRAPHS_USES_TRAITS || (GRAPHS_PATHFINDING && GRAPHS_GRID_GRAPH)
    import Graphs
    import Testing
    @Test func jumpsMatchUnitBreadthFirstSearch() {
        for diagonal in [false, true] {
            let grid = GridGraph(width: 3, height: 3, allowedDirections: diagonal ? .all : .orthogonal)
            let cells = Array(grid.vertices())
            for mask in 0 ..< 512 {
                let walls = Set(cells.enumerated().compactMap { mask & (1 << $0.offset) == 0 ? nil : $0.element })
                for start in cells where !walls.contains(start) {
                    var distances = [start: 0]
                    var queue = [start]
                    while !queue.isEmpty {
                        let vertex = queue.removeFirst()
                        for edge in grid.outgoingEdges(of: vertex) where !walls.contains(edge.destination) && distances[edge.destination] == nil {
                            distances[edge.destination] = distances[vertex, default: 0] + 1
                            queue.append(edge.destination)
                        }
                    }
                    for goal in cells where !walls.contains(goal) {
                        let path = grid.shortestPath(from: start, to: goal, using: .jumpPointSearch(blocked: walls))
                        if path?.edges.count != distances[goal] || path?.vertices.contains(where: walls.contains) == true {
                            Issue.record("Incorrect route for \(start) -> \(goal), mask \(mask), diagonals \(diagonal)")
                            return
                        }
                    }
                }
            }
        }
    }
    @Test func jumpsSkipCorridorExpansions() {
        let grid = GridGraph(width: 100, height: 1)
        var seen = [GridGraph.Vertex]()
        let path = grid.shortestPath(from: .init(x: 0, y: 0), to: .init(x: 99, y: 0), using: .jumpPointSearch().observing { seen.append($0) })
        #expect(path?.edges.count == 99)
        #expect(seen.count <= 2 && !seen.isEmpty)
    }
#endif
