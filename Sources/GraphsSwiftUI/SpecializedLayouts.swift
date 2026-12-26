#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    extension GraphDiagramLayout {
        /// Centers each parent over its children in a breadth-first spanning forest.
        ///
        /// Follows edges in either direction, leaving all arrows intact. The requested
        /// root comes first if present. Other components start at their first ordered vertex.
        public static func tree(root: Vertex, axis: Axis = .vertical) -> Self where Vertex: Equatable {
            Self { vertices, edges, _, options in
                let order = options.ordered(Array(vertices.indices), in: vertices)
                let forest = LayoutForest(order: order, edges: edges, root: vertices.firstIndex(of: root))
                let bands = LayoutBands(axis: axis, configuration: options.configuration)
                return GraphDiagramPlacement(routes: edges, axis: axis) { sizes in
                    forest.tree(sizes: sizes, bands: bands)
                }
            }
        }

        /// Places the root at the center and each additional hop on a new ring.
        ///
        /// Distances ignore edge direction. A missing root defaults to the first
        /// ordered vertex. Disconnected components occupy additional outer rings.
        public static func radial(root: Vertex) -> Self where Vertex: Equatable {
            Self { vertices, edges, _, options in
                let order = options.ordered(Array(vertices.indices), in: vertices)
                let forest = LayoutForest(order: order, edges: edges, root: vertices.firstIndex(of: root))
                return rings(forest.rings, edges: edges, configuration: options.configuration)
            }
        }

        /// Groups vertices of equal degree on rings, highest degree first.
        /// A single highest-degree vertex occupies the center. A loop counts twice.
        public static func concentric() -> Self {
            Self { vertices, edges, _, options in
                var degree = Array(repeating: 0, count: vertices.count)
                for edge in edges {
                    degree[edge.source] += 1
                    degree[edge.destination] += 1
                }
                let order = options.ordered(Array(vertices.indices), in: vertices)
                let groups = Dictionary(grouping: order) { degree[$0] }
                return rings(groups.keys.sorted(by: >).compactMap { groups[$0] }, edges: edges, configuration: options.configuration)
            }
        }

        /// Separates the two sides of a bipartite graph. Each component's first
        /// ordered vertex starts on the first side. On odd cycles some edges
        /// necessarily stay within a side. This layout does not validate bipartiteness.
        public static func bipartite(axis: Axis = .horizontal) -> Self {
            Self { vertices, edges, _, options in
                let order = options.ordered(Array(vertices.indices), in: vertices)
                let forest = LayoutForest(order: order, edges: edges, root: nil)
                let groups = [0, 1].map { side in order.filter { forest.depth[$0] % 2 == side } }
                return LayoutBands(axis: axis, configuration: options.configuration).placement(groups, edges: edges)
            }
        }

        /// Places equal keys in the same column, or row on a vertical timeline.
        /// Distinct times occupy consecutive slots in ascending order, regardless
        /// of the elapsed time between them. Ordering breaks ties within each slot.
        public static func timeline<Time: Comparable>(axis: Axis = .horizontal, by time: @escaping (Vertex) -> Time) -> Self {
            Self { vertices, edges, _, options in
                let times = vertices.map(time)
                let order = options.ordered(Array(vertices.indices), in: vertices)
                var groups: [[Int]] = []
                for index in order.sorted(by: { times[$0] < times[$1] }) {
                    if let previous = groups.last?.last, times[previous] == times[index] {
                        groups[groups.count - 1].append(index)
                    } else {
                        groups.append([index])
                    }
                }
                return LayoutBands(axis: axis, configuration: options.configuration).placement(groups, edges: edges)
            }
        }

        /// Assigns one lane to each key in first appearance order. Dependencies
        /// advance along the axis. Tasks sharing a lane and stage occupy successive slots.
        public static func swimlane<Lane: Hashable>(axis: Axis = .horizontal, by lane: @escaping (Vertex) -> Lane) -> Self {
            Self { vertices, edges, _, options in
                let order = options.ordered(Array(vertices.indices), in: vertices)
                var lanes: [Lane: Int] = [:]
                var rows = Array(repeating: 0, count: vertices.count)
                for index in order {
                    let key = lane(vertices[index])
                    if lanes[key] == nil { lanes[key] = lanes.count }
                    rows[index] = lanes[key, default: 0]
                }
                var columns = Array(repeating: 0, count: vertices.count)
                var start = 0
                for layer in GraphDiagramPlacement.layers(count: vertices.count, edges: edges) {
                    var used: [Int: Int] = [:]
                    for index in options.ordered(layer, in: vertices) {
                        columns[index] = start + used[rows[index], default: 0]
                        used[rows[index], default: 0] += 1
                    }
                    start += used.values.max() ?? 0
                }
                let bands = LayoutBands(axis: axis, configuration: options.configuration)
                return GraphDiagramPlacement(routes: edges, axis: axis) { [columns, rows] sizes in
                    let along = bands.centers(slots: columns, sizes: sizes, along: true)
                    let across = bands.centers(slots: rows, sizes: sizes, along: false)
                    return sizes.indices.map { bands.point(along[$0], across[$0]) }
                }
            }
        }
    }

    private struct LayoutBands: Sendable {
        let axis: Axis
        let configuration: GraphDiagramLayoutConfiguration

        var spacing: CGFloat {
            (axis == .horizontal ? configuration.horizontalSpacing : configuration.verticalSpacing) ?? configuration.spacing ?? 48
        }

        var siblingSpacing: CGFloat {
            (axis == .horizontal ? configuration.verticalSpacing : configuration.horizontalSpacing) ?? configuration.siblingSpacing ?? 24
        }

        func placement(_ groups: [[Int]], edges: [GraphDiagramConnection]) -> GraphDiagramPlacement {
            .layered(groups, edges: edges, axis: axis, spacing: spacing, siblingSpacing: siblingSpacing, alignment: configuration.alignment)
        }

        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            axis == .horizontal ? CGPoint(x: along, y: across) : CGPoint(x: across, y: along)
        }

        func centers(slots: [Int], sizes: [CGSize], along: Bool) -> [CGFloat] {
            let horizontal = along == (axis == .horizontal)
            let alignment = horizontal ? configuration.alignment.x : configuration.alignment.y
            let lengths = sizes.map { horizontal ? $0.width : $0.height }
            var extents = Array(repeating: CGFloat.zero, count: (slots.max() ?? -1) + 1)
            for i in slots.indices { extents[slots[i]] = max(extents[slots[i]], lengths[i]) }
            var cursor: CGFloat = 0
            let origins = extents.map { extent in
                defer { cursor += extent + (along ? spacing : siblingSpacing) }
                return cursor
            }
            return slots.indices.map { i in
                let slot = slots[i]
                return origins[slot] + (extents[slot] - lengths[i]) * alignment + lengths[i] / 2
            }
        }
    }

    private struct LayoutForest: Sendable {
        var roots: [Int] = []
        var depth: [Int]
        var children: [[Int]]
        var traversal: [Int] = []
        var firstComponentCount = 0

        init(order: [Int], edges: [GraphDiagramConnection], root: Int?) {
            // Insert both directions in destination order so BFS honors the requested sibling order.
            var neighbors = Array(repeating: [Int](), count: order.count)
            for edge in edges {
                neighbors[edge.source].append(edge.destination)
                neighbors[edge.destination].append(edge.source)
            }
            let graph = InlineGraph(vertices: order, edges: order.flatMap { v in neighbors[v].map { ($0, v) } })
            depth = Array(repeating: -1, count: order.count)
            children = Array(repeating: [], count: order.count)
            for start in (root.map { [$0] } ?? []) + order where depth[start] < 0 {
                roots.append(start)
                depth[start] = 0
                let component = graph.traverse(from: start, using: .bfs())
                traversal.append(contentsOf: component.vertices)
                if roots.count == 1 { firstComponentCount = component.vertices.count }
                for edge in component.edges where depth[edge.destination] < 0 {
                    depth[edge.destination] = depth[edge.source] + 1
                    children[edge.source].append(edge.destination)
                }
            }
        }

        var rings: [[Int]] {
            var result: [[Int]] = []
            var offset = 0
            for (position, vertex) in traversal.enumerated() {
                if position == firstComponentCount { offset = result.count }
                let ring = offset + depth[vertex]
                if ring == result.count { result.append([]) }
                result[ring].append(vertex)
            }
            return result
        }

        func tree(sizes: [CGSize], bands: LayoutBands) -> [CGPoint] {
            // Measure each subtree on either side of its root. Keeping the two
            // extents separately lets a wide descendant sit entirely to one side.
            let half = sizes.map { (bands.axis == .horizontal ? $0.height : $0.width) / 2 }
            var left = half
            var right = half
            var across = Array(repeating: CGFloat.zero, count: sizes.count)
            for parent in traversal.reversed() {
                guard let first = children[parent].first, let last = children[parent].last else { continue }
                var cursor: CGFloat = 0
                for child in children[parent] {
                    across[child] = cursor + left[child]
                    cursor = across[child] + right[child] + bands.siblingSpacing
                }
                let center = (across[first] + across[last]) / 2
                left[parent] = max(left[parent], center)
                right[parent] = max(right[parent], cursor - bands.siblingSpacing - center)
                for child in children[parent] { across[child] -= center }
            }
            var cursor: CGFloat = 0
            for root in roots {
                across[root] = cursor + left[root]
                cursor = across[root] + right[root] + bands.siblingSpacing
            }
            for parent in traversal {
                for child in children[parent] { across[child] += across[parent] }
            }
            let along = bands.centers(slots: depth, sizes: sizes, along: true)
            return sizes.indices.map { bands.point(along[$0], across[$0]) }
        }
    }

    private func rings(
        _ groups: [[Int]],
        edges: [GraphDiagramConnection],
        configuration: GraphDiagramLayoutConfiguration
    ) -> GraphDiagramPlacement {
        GraphDiagramPlacement(routes: edges) { sizes in
            var points = Array(repeating: CGPoint.zero, count: sizes.count)
            var outer: CGFloat = 0
            let spacing = configuration.spacing ?? 24
            for (index, group) in groups.enumerated() {
                let diameter = group.map { hypot(sizes[$0].width, sizes[$0].height) }.max() ?? 0
                let step = 2 * CGFloat.pi / CGFloat(group.count)
                var radius: CGFloat = index == 0 ? 0 : outer + spacing + diameter / 2
                if group.count > 1 {
                    let gap = configuration.siblingSpacing ?? spacing
                    radius = max(radius, (diameter + gap) / (2 * sin(step / 2)))
                }
                if index > 0 || group.count > 1 { radius = max(radius, configuration.radius ?? 0) }
                outer = radius + diameter / 2
                for (offset, vertex) in group.enumerated() {
                    let angle = CGFloat(configuration.startAngle.radians) + (configuration.clockwise ? step : -step) * CGFloat(offset)
                    points[vertex] = CGPoint(x: radius * cos(angle), y: radius * sin(angle))
                }
            }
            return points
        }
    }
#endif
