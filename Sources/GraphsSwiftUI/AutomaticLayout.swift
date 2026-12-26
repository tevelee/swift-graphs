#if canImport(SwiftUI)
    import SwiftUI

    extension GraphDiagramLayout {
        /// Follows a simple cycle around a ring, centers a hub with at least five
        /// spokes, or arranges an edgeless collection in a grid. Other graphs use layers.
        public static var automatic: Self {
            Self { vertices, edges, directed in
                let count = vertices.count
                if edges.isEmpty {
                    return Self.grid(columns: Int(ceil(sqrt(Double(count))))).prepare(vertices, edges, directed)
                }
                if count >= 3, edges.count == count, let order = cycleOrder(edges, directed: directed) {
                    return .ring(order, around: nil, edges: edges, spacing: 24)
                }
                if count >= 6, edges.count == count - 1, let hub = hubIndex(edges, count: count) {
                    return .ring(vertices.indices.filter { $0 != hub }, around: hub, edges: edges, spacing: 24)
                }
                return Self.layered().prepare(vertices, edges, directed)
            }
        }

        /// Places vertices in row-major order. Each column and row fits its largest label.
        /// Values below one give a single column. Negative spacing is treated as zero.
        public static func grid(columns: Int, spacing: CGFloat = 24) -> Self {
            Self { vertices, edges, _ in
                let width = min(max(columns, 1), max(vertices.count, 1))
                return DiagramPlacement(routes: edges) { sizes in
                    var widths = Array(repeating: CGFloat.zero, count: width)
                    var heights = Array(repeating: CGFloat.zero, count: (sizes.count + width - 1) / width)
                    for (index, size) in sizes.enumerated() {
                        widths[index % width] = max(widths[index % width], size.width)
                        heights[index / width] = max(heights[index / width], size.height)
                    }
                    func centers(_ lengths: [CGFloat]) -> [CGFloat] {
                        var origin: CGFloat = 0
                        return lengths.map { length in
                            defer { origin += length + max(0, spacing) }
                            return origin + length / 2
                        }
                    }
                    let x = centers(widths)
                    let y = centers(heights)
                    return sizes.indices.map { CGPoint(x: x[$0 % width], y: y[$0 / width]) }
                }
            }
        }

        /// Places one vertex at the center and the others clockwise around it.
        /// If the center is absent, all vertices lie on the ring.
        public static func circular(center: Vertex, spacing: CGFloat = 24) -> Self where Vertex: Equatable {
            Self { vertices, edges, _ in
                let hub = vertices.firstIndex(of: center)
                return .ring(vertices.indices.filter { $0 != hub }, around: hub, edges: edges, spacing: spacing)
            }
        }

        /// Places vertices using their measured sizes and the connections between them.
        ///
        /// Return one finite center per vertex, in the supplied order. Coordinates
        /// can be negative. SwiftUI can call the closure on a background thread.
        public static func custom(
            _ centers:
                @escaping @Sendable (
                    _ vertices: [(vertex: Vertex, size: CGSize)],
                    _ edges: [(source: Vertex, destination: Vertex)]
                ) -> [CGPoint]
        ) -> Self where Vertex: Sendable {
            Self { vertices, edges, _ in
                let connections = edges.map { (vertices[$0.source], vertices[$0.destination]) }
                return DiagramPlacement(routes: edges) { sizes in
                    let points = centers(Array(zip(vertices, sizes)), connections)
                    precondition(
                        points.count == vertices.count && points.allSatisfy { $0.x.isFinite && $0.y.isFinite },
                        "A custom diagram layout must return one finite center per vertex."
                    )
                    return points
                }
            }
        }
    }

    extension DiagramPlacement {
        static func ring(_ order: [Int], around hub: Int?, edges: [DiagramConnection], spacing: CGFloat) -> Self {
            DiagramPlacement(routes: edges) { sizes in
                var points = Array(repeating: CGPoint.zero, count: sizes.count)
                guard sizes.count > 1, !order.isEmpty else { return points }
                let diameter = order.map { hypot(sizes[$0].width, sizes[$0].height) }.max() ?? 0
                let gap = max(spacing, 0)
                let step = 2 * CGFloat.pi / CGFloat(order.count)
                var radius = order.count > 1 ? (diameter + gap) / (2 * sin(step / 2)) : 0
                if let hub {
                    radius = max(radius, (hypot(sizes[hub].width, sizes[hub].height) + diameter) / 2 + gap)
                }
                for (offset, vertex) in order.enumerated() {
                    let angle = CGFloat(offset) * step
                    points[vertex] = CGPoint(x: radius * sin(angle), y: -radius * cos(angle))
                }
                return points
            }
        }
    }

    // Only recognize a single cycle visiting every vertex. In particular, a
    // directed diamond also has four edges and four vertices.
    private func cycleOrder(_ edges: [DiagramConnection], directed: Bool) -> [Int]? {
        var next = Array(repeating: [Int](), count: edges.count)
        for edge in edges {
            next[edge.source].append(edge.destination)
            if !directed { next[edge.destination].append(edge.source) }
        }
        guard next.allSatisfy({ $0.count == (directed ? 1 : 2) }) else { return nil }
        var seen = Array(repeating: false, count: next.count)
        var order: [Int] = []
        var vertex = 0
        while !seen[vertex] {
            seen[vertex] = true
            guard let following = next[vertex].first(where: { $0 != order.last }) else { return nil }
            order.append(vertex)
            vertex = following
        }
        return vertex == 0 && order.count == next.count ? order : nil
    }

    private func hubIndex(_ edges: [DiagramConnection], count: Int) -> Int? {
        var degrees = Array(repeating: 0, count: count)
        for edge in edges {
            guard edge.source != edge.destination else { return nil }
            degrees[edge.source] += 1
            degrees[edge.destination] += 1
        }
        guard let hub = degrees.firstIndex(of: edges.count),
            degrees.indices.allSatisfy({ $0 == hub || degrees[$0] == 1 })
        else { return nil }
        return hub
    }
#endif
