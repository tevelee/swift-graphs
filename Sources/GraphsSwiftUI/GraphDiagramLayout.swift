#if canImport(SwiftUI)
    import SwiftUI

    /// The arrangement of vertices in a graph diagram.
    ///
    /// The diagram measures the styled views before positioning them. It sizes
    /// itself to fit the result, so large diagrams can scroll in a scroll view.
    public struct GraphDiagramLayout<Vertex> {
        var options = Options()
        /// Prepares the underlying layout using supplied options, before applying reversal and routing overrides.
        public let build: ([Vertex], [GraphDiagramConnection], Bool, Options) -> GraphDiagramPlacement

        /// Prepares a reusable placement from descriptors, indexed connections and graph direction.
        /// Use this when the arrangement needs topology before measuring the vertex views.
        public init(_ build: @escaping ([Vertex], [GraphDiagramConnection], Bool, Options) -> GraphDiagramPlacement) {
            self.build = build
        }

        /// Resolves the layout for the given vertex and edge lists.
        public func prepare(_ vertices: [Vertex], _ edges: [GraphDiagramConnection], _ directed: Bool) -> GraphDiagramPlacement {
            var placement = build(vertices, edges, directed, options)
            if let routing = options.routing { placement.routing = routing }
            precondition(
                placement.routes.elementsEqual(edges) {
                    $0.source == $1.source && $0.destination == $1.destination
                },
                "Preserve the order and endpoints of the connections."
            )
            if options.reverse {
                let original = placement
                placement = GraphDiagramPlacement(routes: original.routes, axis: original.axis) { sizes in
                    original.positions(sizes).map { point in
                        original.axis == .vertical ? CGPoint(x: point.x, y: -point.y) : CGPoint(x: -point.x, y: point.y)
                    }
                }
                placement.routing = original.routing
                placement.ports = original.ports
            }
            if let ports = options.ports { placement.ports = ports }
            return placement
        }

        /// Places each vertex at the given center in points. The diagram translates
        /// the result to fit its contents, preserving relative positions.
        public static func positioned(_ center: @escaping (Vertex) -> CGPoint) -> Self {
            Self { vertices, edges, _, _ in
                let centers = vertices.map(center)
                return GraphDiagramPlacement(routes: edges) { _ in centers }
            }
        }

        /// Arranges vertices clockwise starting at the top, in vertex list order.
        /// Spacing is a lower bound on the gap between adjacent views.
        public static func circular(spacing: CGFloat = 24) -> Self {
            Self { vertices, edges, _, options in
                .ring(
                    options.ordered(Array(vertices.indices), in: vertices),
                    around: nil,
                    edges: edges,
                    spacing: options.configuration.spacing ?? spacing,
                    configuration: options.configuration
                )
            }
        }

        /// Places sources first, then their successors in successive layers.
        ///
        /// For an acyclic graph every edge advances at least one layer. If a
        /// cycle blocks progress, the first remaining vertex starts a new layer.
        /// For an undirected graph the stored orientation determines the layers.
        public static func layered(axis: Axis = .horizontal, spacing: CGFloat = 64, siblingSpacing: CGFloat = 20) -> Self {
            Self { vertices, edges, _, options in
                var groups = GraphDiagramPlacement.layers(count: vertices.count, edges: edges)
                if options.configuration.minimizesCrossings {
                    groups = reduceCrossings(groups, count: vertices.count, edges: edges)
                }
                return .layered(
                    groups.map { options.ordered($0, in: vertices) },
                    edges: edges,
                    axis: axis,
                    spacing: (axis == .horizontal ? options.configuration.horizontalSpacing : options.configuration.verticalSpacing) ?? options.configuration
                        .spacing ?? spacing,
                    siblingSpacing: (axis == .horizontal ? options.configuration.verticalSpacing : options.configuration.horizontalSpacing) ?? options
                        .configuration.siblingSpacing ?? siblingSpacing,
                    alignment: options.configuration.alignment
                )
            }
        }
    }

    extension GraphDiagramPlacement {
        /// Places a partition of the vertex indices in ordered layers. Each index must occur exactly once.
        public static func layered(
            _ groups: [[Int]],
            edges: [GraphDiagramConnection],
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
            return GraphDiagramPlacement(routes: routes, axis: axis) { sizes in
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

    extension GraphDiagramPlacement {
        /// Groups vertices by predecessor depth. Breaks cycles in vertex list order.
        public static func layers(count: Int, edges: [GraphDiagramConnection]) -> [[Int]] {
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
    }
    private func reduceCrossings(_ groups: [[Int]], count: Int, edges: [GraphDiagramConnection]) -> [[Int]] {
        var incoming = Array(repeating: [Int](), count: count)
        for edge in edges { incoming[edge.destination].append(edge.source) }
        var rank = Array(repeating: -1, count: count)
        return groups.map { layer in
            let scored = layer.enumerated().map { index, vertex in
                let parents = incoming[vertex].map { rank[$0] }.filter { $0 >= 0 }
                let score = parents.isEmpty ? Double(index) : Double(parents.reduce(0, +)) / Double(parents.count)
                return (vertex, score)
            }
            let sorted = scored.sorted { $0.1 < $1.1 }.map(\.0)
            for (index, vertex) in sorted.enumerated() { rank[vertex] = index }
            return sorted
        }
    }
#endif
