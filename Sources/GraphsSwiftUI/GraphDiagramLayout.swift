#if canImport(SwiftUI)
    import SwiftUI

    /// The arrangement of vertices in a graph diagram.
    ///
    /// The diagram measures the styled views before positioning them. It sizes
    /// itself to fit the result, so large diagrams can scroll in a scroll view.
    public struct GraphDiagramLayout<Vertex> {
        var options = Options()
        let build: ([Vertex], [DiagramConnection], Bool, Options) -> DiagramPlacement

        func prepare(_ vertices: [Vertex], _ edges: [DiagramConnection], _ directed: Bool) -> DiagramPlacement {
            var placement = build(vertices, edges, directed, options)
            placement.routing = options.routing
            return placement
        }

        /// Places each vertex at the given center in points. The diagram translates
        /// the result to fit its contents, preserving relative positions.
        public static func positioned(_ center: @escaping (Vertex) -> CGPoint) -> Self {
            Self { vertices, edges, _, _ in
                let centers = vertices.map(center)
                return DiagramPlacement(routes: edges) { _ in centers }
            }
        }

        /// Arranges vertices clockwise starting at the top, in vertex list order.
        /// Spacing is a lower bound on the gap between adjacent views.
        public static func circular(spacing: CGFloat = 24) -> Self {
            Self { vertices, edges, _, options in
                .ring(options.ordered(Array(vertices.indices), in: vertices), around: nil, edges: edges, spacing: options.configuration.spacing ?? spacing)
            }
        }

        /// Places sources first, then their successors in successive layers.
        ///
        /// For an acyclic graph every edge advances at least one layer. If a
        /// cycle blocks progress, the first remaining vertex starts a new layer.
        /// For an undirected graph the stored orientation determines the layers.
        public static func layered(axis: Axis = .horizontal, spacing: CGFloat = 64, siblingSpacing: CGFloat = 20) -> Self {
            Self { vertices, edges, _, options in
                let groups = layers(count: vertices.count, edges: edges)
                return .layered(
                    groups.map { options.ordered($0, in: vertices) },
                    edges: edges,
                    axis: axis,
                    spacing: options.configuration.spacing ?? spacing,
                    siblingSpacing: options.configuration.siblingSpacing ?? siblingSpacing,
                    alignment: options.configuration.alignment
                )
            }
        }
    }

    extension DiagramPlacement {
        static func layered(
            _ groups: [[Int]],
            edges: [DiagramConnection],
            axis: Axis,
            spacing: CGFloat,
            siblingSpacing: CGFloat = 0,
            alignment: UnitPoint = .center
        ) -> Self {
            var ranks = Array(repeating: 0, count: groups.reduce(0) { $0 + $1.count })
            for (rank, layer) in groups.enumerated() {
                for index in layer { ranks[index] = rank }
            }
            var routes = edges
            for (index, edge) in edges.enumerated() where abs(ranks[edge.source] - ranks[edge.destination]) > 1 {
                routes[index].bypass = axis
            }
            return DiagramPlacement(routes: routes, axis: axis) { sizes in
                func along(_ size: CGSize) -> CGFloat { axis == .horizontal ? size.width : size.height }
                func across(_ size: CGSize) -> CGFloat { axis == .horizontal ? size.height : size.width }
                var centers = Array(repeating: CGPoint.zero, count: sizes.count)
                var origin: CGFloat = 0
                for layer in groups {
                    let depth = layer.map { along(sizes[$0]) }.max() ?? 0
                    let span = layer.reduce(CGFloat.zero) { $0 + across(sizes[$1]) } + CGFloat(layer.count - 1) * siblingSpacing
                    var offset = -span * (axis == .horizontal ? alignment.y : alignment.x)
                    for index in layer {
                        let extent = along(sizes[index])
                        let x = origin + extent / 2 + (depth - extent) * (axis == .horizontal ? alignment.x : alignment.y)
                        let y = offset + across(sizes[index]) / 2
                        centers[index] = axis == .horizontal ? CGPoint(x: x, y: y) : CGPoint(x: y, y: x)
                        offset += across(sizes[index]) + siblingSpacing
                    }
                    origin += depth + spacing
                }
                return centers
            }
        }
    }

    private func layers(count: Int, edges: [DiagramConnection]) -> [[Int]] {
        var successors = Array(repeating: [Int](), count: count)
        var incoming = Array(repeating: 0, count: count)
        for edge in edges where edge.source != edge.destination {
            successors[edge.source].append(edge.destination)
            incoming[edge.destination] += 1
        }

        var result: [[Int]] = []
        var ready = incoming.indices.filter { incoming[$0] == 0 }
        var first = 0
        while first < count {
            if ready.isEmpty {
                while first < count && incoming[first] < 0 { first += 1 }
                guard first < count else { break }
                ready = [first]
            }
            result.append(ready)
            let layer = ready
            ready = []
            for vertex in layer {
                incoming[vertex] = -1
                for destination in successors[vertex] {
                    incoming[destination] -= 1
                    if incoming[destination] == 0 { ready.append(destination) }
                }
            }
        }
        return result
    }
#endif
