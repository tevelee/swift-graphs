#if canImport(SwiftUI)
    import SwiftUI

    extension GraphDiagramLayout {
        /// Follows a simple cycle around a ring or an undirected path along a row.
        /// Centers a hub with at least five spokes and places isolated collections
        /// in a grid. Other graphs use layers.
        public static var automatic: Self {
            Self { vertices, edges, directed, options in
                let gap = options.configuration.spacing
                let count = vertices.count
                if edges.isEmpty {
                    return Self.grid(columns: Int(ceil(sqrt(Double(count))))).build(vertices, edges, directed, options)
                }
                if count >= 3, edges.count == count || (!directed && edges.count == count - 1),
                    let order = pathOrCycleOrder(
                        edges,
                        count: count,
                        directed: directed,
                        precedes: {
                            options.precedes?(vertices[$0], vertices[$1]) ?? false
                        }
                    )
                {
                    if edges.count < count {
                        return .layered(order.map { [$0] }, edges: edges, axis: .horizontal, spacing: gap ?? 64)
                    }
                    return .ring(order, around: nil, edges: edges, spacing: gap ?? 24, configuration: options.configuration)
                }
                if count >= 6, edges.count == count - 1, let hub = hubIndex(edges, count: count) {
                    let spokes = options.ordered(vertices.indices.filter { $0 != hub }, in: vertices)
                    return .ring(spokes, around: hub, edges: edges, spacing: gap ?? 24, configuration: options.configuration)
                }
                return Self.layered().build(vertices, edges, directed, options)
            }
        }

        /// Places vertices in row-major order. Each column and row fits its largest label.
        /// Values below one give a single column. Negative spacing is treated as zero.
        public static func grid(columns: Int, spacing: CGFloat = 24) -> Self {
            Self { vertices, edges, _, options in
                let order = options.ordered(Array(vertices.indices), in: vertices)
                let width = min(max(columns, 1), max(vertices.count, 1))
                let alignment = options.configuration.alignment
                let rowGap = options.configuration.verticalSpacing ?? options.configuration.spacing ?? max(0, spacing)
                let columnGap = options.configuration.horizontalSpacing ?? options.configuration.siblingSpacing ?? rowGap
                return GraphDiagramPlacement(routes: edges) { sizes in
                    var widths = Array(repeating: CGFloat.zero, count: width)
                    var heights = Array(repeating: CGFloat.zero, count: (sizes.count + width - 1) / width)
                    for (slot, index) in order.enumerated() {
                        widths[slot % width] = max(widths[slot % width], sizes[index].width)
                        heights[slot / width] = max(heights[slot / width], sizes[index].height)
                    }
                    func origins(_ lengths: [CGFloat], gap: CGFloat) -> [CGFloat] {
                        var origin: CGFloat = 0
                        return lengths.map { length in
                            defer { origin += length + gap }
                            return origin
                        }
                    }
                    let x = origins(widths, gap: columnGap)
                    let y = origins(heights, gap: rowGap)
                    var points = Array(repeating: CGPoint.zero, count: sizes.count)
                    for (slot, index) in order.enumerated() {
                        let column = slot % width
                        let row = slot / width
                        let size = sizes[index]
                        points[index] = CGPoint(
                            x: x[column] + (widths[column] - size.width) * alignment.x + size.width / 2,
                            y: y[row] + (heights[row] - size.height) * alignment.y + size.height / 2
                        )
                    }
                    return points
                }
            }
        }

        /// Places one vertex at the center and the others clockwise around it.
        /// If the center is absent, all vertices lie on the ring.
        public static func circular(center: Vertex, spacing: CGFloat = 24) -> Self where Vertex: Equatable {
            Self { vertices, edges, _, options in
                let hub = vertices.firstIndex(of: center)
                let order = options.ordered(vertices.indices.filter { $0 != hub }, in: vertices)
                return .ring(order, around: hub, edges: edges, spacing: options.configuration.spacing ?? spacing, configuration: options.configuration)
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
            custom { vertices, edges, _ in centers(vertices, edges) }
        }

        /// Places vertices using their measured sizes, connections and layout modifiers.
        /// Return one finite center per vertex in the order received, including any
        /// ordering applied with `ordered(by:)`. The connections retain graph order.
        public static func custom(
            _ centers:
                @escaping @Sendable (
                    _ vertices: [(vertex: Vertex, size: CGSize)],
                    _ edges: [(source: Vertex, destination: Vertex)],
                    _ configuration: GraphDiagramLayoutConfiguration
                ) -> [CGPoint]
        ) -> Self where Vertex: Sendable {
            Self { vertices, edges, _, options in
                let configuration = options.configuration
                let order = options.ordered(Array(vertices.indices), in: vertices)
                let connections = edges.map { (vertices[$0.source], vertices[$0.destination]) }
                return GraphDiagramPlacement(routes: edges) { sizes in
                    let points = centers(order.map { (vertices[$0], sizes[$0]) }, connections, configuration)
                    precondition(
                        points.count == vertices.count && points.allSatisfy { $0.x.isFinite && $0.y.isFinite },
                        "A custom diagram layout must return one finite center per vertex."
                    )
                    var result = Array(repeating: CGPoint.zero, count: vertices.count)
                    for (index, point) in zip(order, points) { result[index] = point }
                    return result
                }
            }
        }
    }

    extension GraphDiagramPlacement {
        /// Arranges vertex indices around a ring, with an optional hub.
        public static func ring(
            _ order: [Int],
            around hub: Int?,
            edges: [GraphDiagramConnection],
            spacing: CGFloat,
            configuration: GraphDiagramLayoutConfiguration
        ) -> Self {
            GraphDiagramPlacement(routes: edges) { sizes in
                var points = Array(repeating: CGPoint.zero, count: sizes.count)
                guard sizes.count > 1, !order.isEmpty else { return points }
                let diameter = order.map { hypot(sizes[$0].width, sizes[$0].height) }.max() ?? 0
                let gap = max(spacing, 0)
                let step = 2 * CGFloat.pi / CGFloat(order.count)
                var radius = order.count > 1 ? (diameter + gap) / (2 * sin(step / 2)) : 0
                if let hub {
                    radius = max(radius, (hypot(sizes[hub].width, sizes[hub].height) + diameter) / 2 + gap)
                }
                if let fixed = configuration.radius { radius = fixed }
                let phase = CGFloat(configuration.startAngle.radians + .pi / 2)
                for (offset, vertex) in order.enumerated() {
                    let angle = phase + CGFloat(offset) * step * (configuration.clockwise ? 1 : -1)
                    points[vertex] = CGPoint(x: radius * sin(angle), y: -radius * cos(angle))
                }
                return points
            }
        }
    }

    // Visit every vertex to rule out disconnected cycles and paths with a separate cycle.
    private func pathOrCycleOrder(
        _ edges: [GraphDiagramConnection],
        count: Int,
        directed: Bool,
        precedes: (Int, Int) -> Bool
    ) -> [Int]? {
        var next = Array(repeating: [Int](), count: count)
        for edge in edges {
            next[edge.source].append(edge.destination)
            if !directed { next[edge.destination].append(edge.source) }
        }
        let isCycle = edges.count == count
        let start: Int
        if isCycle {
            guard next.allSatisfy({ $0.count == (directed ? 1 : 2) }),
                let first = next.indices.min(by: precedes)
            else { return nil }
            start = first
            if !directed, precedes(next[start][1], next[start][0]) {
                next[start].reverse()
            }
        } else {
            guard let endpoint = next.indices.lazy.filter({ next[$0].count == 1 }).min(by: precedes),
                next.allSatisfy({ $0.count <= 2 })
            else { return nil }
            start = endpoint
        }
        var seen = Array(repeating: false, count: next.count)
        var order: [Int] = []
        var vertex = start
        while !seen[vertex] {
            seen[vertex] = true
            let following = next[vertex].first { $0 != order.last }
            order.append(vertex)
            guard let following else { break }
            vertex = following
        }
        return order.count == count && (!isCycle || vertex == start) ? order : nil
    }

    private func hubIndex(_ edges: [GraphDiagramConnection], count: Int) -> Int? {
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
