#if !GRAPHS_USES_TRAITS || (GRAPHS_PATHFINDING && GRAPHS_GRID_GRAPH)
    extension ShortestPathAlgorithm where Self == JumpPointSearch {
        /// Searches a four- or eight-connected grid with unit edge costs.
        /// Diagonals, when enabled, may pass between blocked cells as in GridGraph.
        @inlinable
        public static func jumpPointSearch(blocked: Set<GridGraph.Vertex> = []) -> Self { .init(blocked: blocked.contains) }

        /// Tests occupancy on demand. The predicate must remain stable throughout the query.
        @inlinable
        public static func jumpPointSearch(blocked: @escaping (GridGraph.Vertex) -> Bool) -> Self { .init(blocked: blocked) }
    }

    /// Skips symmetric paths through open cells. Observers see jump points expanded by A*.
    public struct JumpPointSearch: ShortestPathAlgorithm {
        public typealias Graph = GridGraph
        public typealias Event = RouteSearchEvent<GridGraph.Vertex>
        @usableFromInline let blocked: (GridGraph.Vertex) -> Bool

        @inlinable
        init(blocked: @escaping (GridGraph.Vertex) -> Bool) {
            self.blocked = blocked
        }

        /// Returns a path containing all the original unit edges. Requires orthogonal or all directions.
        public func shortestPath(
            from source: GridGraph.Vertex,
            to destination: GridGraph.Vertex,
            in graph: GridGraph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<GridGraph.Vertex, GridGraph.Edge>? {
            let directions = Set(graph.allowedDirections)
            let diagonal = directions == Set(GridDirection.allCases)
            precondition(diagonal || directions == Set([.left, .right, .up, .down]))
            func open(_ p: GridGraph.Vertex) -> Bool { p.isInside(width: graph.width, height: graph.height) && !blocked(p) }
            guard open(source), open(destination) else { return nil }
            func distance(_ a: GridGraph.Vertex, _ b: GridGraph.Vertex) -> UInt {
                let dx = UInt(abs(a.x - b.x))
                let dy = UInt(abs(a.y - b.y))
                return diagonal ? max(dx, dy) : dx + dy
            }
            // A straight jump ends when a side route can no longer be taken symmetrically.
            // Four-way paths take horizontal moves first, so probe the vertical rays at each turn.
            func jump(_ start: GridGraph.Vertex, _ dx: Int, _ dy: Int) -> GridGraph.Vertex? {
                var point = start
                while true {
                    point = point.offset(dx, dy)
                    guard open(point) else { return nil }
                    if point == destination { return point }
                    if dx != 0 && dy != 0 {
                        if (!open(point.offset(-dx, 0)) && open(point.offset(-dx, dy))) || (!open(point.offset(0, -dy)) && open(point.offset(dx, -dy)))
                            || jump(point, dx, 0) != nil || jump(point, 0, dy) != nil
                        {
                            return point
                        }
                    } else {
                        for sign in [-1, 1] {
                            let side = point.offset(sign * dy, sign * dx)
                            if diagonal {
                                if !open(side) && open(side.offset(dx, dy)) { return point }
                            } else if open(side) && !open(side.offset(-dx, -dy)) {
                                return point
                            }
                        }
                        if !diagonal && dx != 0 && (jump(point, 0, 1) != nil || jump(point, 0, -1) != nil) { return point }
                    }
                }
            }
            typealias Jumps = LazyIncidenceGraph<GridGraph.Vertex, SimpleEdge<GridGraph.Vertex>, [SimpleEdge<GridGraph.Vertex>]>
            let jumps = Jumps { vertex in
                observation?.receive(.vertexExamined(vertex))
                return graph.allowedDirections.compactMap { direction in
                    let (dx, dy) = GridGraph.delta(for: direction)
                    return jump(vertex, dx, dy).map { SimpleEdge(source: vertex, destination: $0) }
                }
            }
            let weight = CostDefinition<Jumps, UInt> { edge, _ in distance(edge.source, edge.destination) }
            let estimate = Heuristic<Jumps, UInt> { vertex, _ in distance(vertex, destination) }
            guard let route = jumps.shortestPath(from: source, to: destination, using: .aStar(weight: weight, heuristic: estimate)) else { return nil }
            var steps: [(vertex: GridGraph.Vertex, edge: GridGraph.Edge)] = []
            for edge in route.edges {
                var v = edge.source
                let dx = (edge.destination.x - v.x).signum()
                let dy = (edge.destination.y - v.y).signum()
                while v != edge.destination {
                    let next = v.offset(dx, dy)
                    steps.append((next, .init(source: v, destination: next)))
                    v = next
                }
            }
            return GraphPath(from: source, following: steps)
        }
    }

    extension GridGraph.Vertex {
        func offset(_ dx: Int, _ dy: Int) -> Self { .init(x: x + dx, y: y + dy) }
    }
#endif
