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
        var seen: [GridGraph.Vertex] = []
        let path = grid.shortestPath(from: .init(x: 0, y: 0), to: .init(x: 99, y: 0), using: .jumpPointSearch().observing(.vertexExamined) { seen.append($0) })
        #expect(path?.edges.count == 99)
        #expect(seen.count <= 2 && !seen.isEmpty)
    }
    @Test func longJumpsAndTurnsMatchUnitDistances() {
        for diagonal in [false, true] {
            let grid = GridGraph(width: 10, height: 9, allowedDirections: diagonal ? .all : .orthogonal)
            let start = GridGraph.Vertex(x: 0, y: 0)
            let goal = GridGraph.Vertex(x: 9, y: 8)
            for seed in 0 ..< 384 {
                var state = UInt64(seed)
                var walls = Set<GridGraph.Vertex>()
                for v in grid.vertices() where v != start && v != goal {
                    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                    if state >> 32 < 1_400_000_000 { walls.insert(v) }
                }
                let graph = LazyIncidenceGraph<GridGraph.Vertex, SimpleEdge<GridGraph.Vertex>, [SimpleEdge<GridGraph.Vertex>]> { v in
                    grid.outgoingEdges(of: v).compactMap { edge in
                        walls.contains(edge.destination) ? nil : .init(source: v, destination: edge.destination)
                    }
                }
                let expected = graph.shortestPath(from: start, to: goal, using: .bfs())
                let actual = grid.shortestPath(from: start, to: goal, using: .jumpPointSearch(blocked: walls))
                #expect(actual?.edges.count == expected?.edges.count, "seed \(seed), diagonal \(diagonal)")
                if let path = actual {
                    #expect(path.edges.allSatisfy { grid.edge(from: $0.source, to: $0.destination) == $0 && !walls.contains($0.destination) })
                }
            }
        }
    }
#endif
