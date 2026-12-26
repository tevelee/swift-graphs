#if canImport(SwiftUI)
    import SwiftUI

    extension GraphDiagramLayout {
        /// Balances repulsion between vertices with attraction along edges.
        ///
        /// The initial spiral follows vertex order. Each pass cools the simulation
        /// and a final sweep separates overlapping labels. The result is deterministic
        /// for a fixed order, topology, iteration count and measured sizes.
        ///
        /// - Parameter iterations: Number of passes, clamped to 0...200.
        /// - Returns: A layout for small networks.
        /// - Complexity: Each pass takes O(V² + E) time. Use this for small networks.
        public static func forceDirected(iterations: Int = 60) -> Self {
            Self { vertices, edges, _, options in
                let order = options.ordered(Array(vertices.indices), in: vertices)
                let gap = options.configuration.spacing ?? 24
                let passes = min(200, max(0, iterations))
                // Isolated vertices have no springs to balance repulsion.
                var gravity = Array(repeating: CGFloat(2), count: order.count)
                for edge in edges where edge.source != edge.destination {
                    gravity[edge.source] = 0.2
                    gravity[edge.destination] = 0.2
                }
                return GraphDiagramPlacement(routes: edges) { [gravity] sizes in
                    guard sizes.count > 1 else { return Array(repeating: .zero, count: sizes.count) }
                    let diameter = sizes.map { hypot($0.width, $0.height) }.max() ?? 0
                    let ideal = max(1, diameter + gap)
                    var points = Array(repeating: CGPoint.zero, count: sizes.count)
                    for (rank, vertex) in order.enumerated() {
                        let angle = CGFloat(rank) * .pi * (3 - sqrt(5))
                        let radius = ideal * sqrt(CGFloat(rank))
                        points[vertex] = CGPoint(x: radius * cos(angle), y: radius * sin(angle))
                    }
                    for step in 0 ..< passes {
                        let limit = ideal * 0.4 * CGFloat(passes - step) / CGFloat(passes)
                        relax(&points, edges: edges, gravity: gravity, ideal: ideal, limit: limit)
                    }
                    // Sweep from left to right, respecting the measured rectangles.
                    // Moving only the later label keeps earlier separations intact.
                    let sorted = points.indices.sorted { points[$0].x < points[$1].x }
                    for (position, i) in sorted.enumerated() {
                        for j in sorted.prefix(position) {
                            let height = (sizes[i].height + sizes[j].height) / 2
                            if abs(points[i].y - points[j].y) < height + gap {
                                let width = (sizes[i].width + sizes[j].width) / 2
                                points[i].x = max(points[i].x, points[j].x + width + gap)
                            }
                        }
                    }
                    return points
                }
            }
        }
    }

    private func relax(_ points: inout [CGPoint], edges: [GraphDiagramConnection], gravity: [CGFloat], ideal: CGFloat, limit: CGFloat) {
        var motion = zip(points, gravity).map { point, pull in CGVector(dx: -pull * point.x, dy: -pull * point.y) }
        func push(_ i: Int, _ j: Int, attraction: Bool) {
            let dx = points[i].x - points[j].x
            let dy = points[i].y - points[j].y
            let distance = max(0.01, hypot(dx, dy))
            let scale = attraction ? -distance / ideal : ideal * ideal / (distance * distance)
            motion[i].dx += dx * scale
            motion[i].dy += dy * scale
            motion[j].dx -= dx * scale
            motion[j].dy -= dy * scale
        }
        for i in points.indices {
            for j in 0 ..< i { push(i, j, attraction: false) }
        }
        for edge in edges where edge.source != edge.destination {
            push(edge.source, edge.destination, attraction: true)
        }
        for (i, vector) in motion.enumerated() {
            let scale = min(1, limit / max(0.01, hypot(vector.dx, vector.dy)))
            points[i].x += vector.dx * scale
            points[i].y += vector.dy * scale
        }
    }
#endif
