#if !GRAPHS_USES_TRAITS || (GRAPHS_PATHFINDING && GRAPHS_GRID_GRAPH)
    extension WaypointAlgorithm where Self == ThetaStar {
        /// Basic Theta* with Euclidean lengths. Blocked cells include their corners.
        public static func thetaStar(blocked: Set<GridGraph.Vertex> = []) -> Self { .init(blocked: blocked) }
    }

    /// Relaxes visible shortcuts while searching. This does not guarantee a globally shortest polyline.
    /// Use an orthogonal or eight-connected grid. Direction restrictions do not constrain visible shortcuts.
    public struct ThetaStar: WaypointAlgorithm {
        public typealias Event = GridGraph.Vertex
        let blocked: Set<Event>

        private func length(_ a: Event, _ b: Event) -> Double {
            let dx = Double(a.x - b.x)
            let dy = Double(a.y - b.y)
            return (dx * dx + dy * dy).squareRoot()
        }

        // Compare the next horizontal and vertical cell boundary crossing times.
        // At an exact corner the segment touches both side cells.
        private func visible(_ a: Event, _ b: Event) -> Bool {
            let dx = abs(b.x - a.x)
            let dy = abs(b.y - a.y)
            let sx = (b.x - a.x).signum()
            let sy = (b.y - a.y).signum()
            var p = a
            var error = dy - dx
            while p != b {
                if error == 0 {
                    if blocked.contains(p.offset(sx, 0)) || blocked.contains(p.offset(0, sy)) { return false }
                    p = p.offset(sx, sy)
                    error += 2 * (dy - dx)
                } else if error < 0 {
                    p = p.offset(sx, 0)
                    error += 2 * dy
                } else {
                    p = p.offset(0, sy)
                    error -= 2 * dx
                }
                if blocked.contains(p) { return false }
            }
            return true
        }

        /// Returns a sequence of mutually visible consecutive cell centers.
        public func waypoints(from source: Event, to destination: Event, in graph: GridGraph, observation: AlgorithmObservation<Event>?) -> [Event]? {
            let directions = Set(graph.allowedDirections)
            precondition(directions == Set(GridDirection.allCases) || directions == Set([.left, .right, .up, .down]))
            for vertex in [source, destination] {
                guard vertex.isInside(width: graph.width, height: graph.height), !blocked.contains(vertex) else { return nil }
            }
            var queue = HeapFrontier<Event, Double>()
            var closed = Set<Event>()
            var parent = [source: source]
            var costs = [source: 0.0]
            queue.insert(source, at: length(source, destination))
            while let (v, _) = queue.pop() {
                guard closed.insert(v).inserted, let previous = parent[v] else { continue }
                observation?.receive(v)
                if v == destination {
                    var route = [v]
                    var current = v
                    while current != source, let next = parent[current] {
                        route.append(next)
                        current = next
                    }
                    return route.reversed()
                }
                for edge in graph.outgoingEdges(of: v) {
                    let next = edge.destination
                    guard !closed.contains(next), visible(v, next) else { continue }
                    let via = visible(previous, next) ? previous : v
                    guard let prefix = costs[via] else { continue }
                    let candidate = prefix + length(via, next)
                    if candidate < costs[next, default: .infinity] {
                        parent[next] = via
                        costs[next] = candidate
                        queue.insert(next, at: candidate + length(next, destination))
                    }
                }
            }
            return nil
        }
    }
#endif
