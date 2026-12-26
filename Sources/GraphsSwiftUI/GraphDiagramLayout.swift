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
                let layers = GraphDiagramPlacement.layers(count: vertices.count, edges: edges)
                let ordered = { options.ordered($0, in: vertices) }
                var groups = layers.map(ordered)
                if options.configuration.minimizesCrossings {
                    let sweep = LayerSweep(groups, count: vertices.count, edges: edges)
                    groups = sweep.improve(groups, passes: options.configuration.crossingPasses, ordered: ordered)
                }
                return .layered(
                    groups,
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

    // Only adjacent layers use direct routes. Long edges take a separate bypass.
    private struct LayerSweep {
        let earlier: [[Int]]
        let later: [[Int]]

        init(_ layers: [[Int]], count: Int, edges: [GraphDiagramConnection]) {
            var depth = Array(repeating: 0, count: count)
            for (index, layer) in layers.enumerated() {
                for vertex in layer { depth[vertex] = index }
            }
            var up = Array(repeating: [Int](), count: count)
            var down = up
            for edge in edges where abs(depth[edge.source] - depth[edge.destination]) == 1 {
                let forward = depth[edge.source] < depth[edge.destination]
                let a = forward ? edge.source : edge.destination
                let b = forward ? edge.destination : edge.source
                up[b].append(a)
                down[a].append(b)
            }
            earlier = up
            later = down
        }

        func improve(_ layers: [[Int]], passes: Int, ordered: ([Int]) -> [Int]) -> [[Int]] {
            var groups = layers
            var rank = Array(repeating: 0, count: earlier.count)
            for layer in groups {
                for (index, vertex) in layer.enumerated() { rank[vertex] = index }
            }
            var best = groups
            var score = crossings(groups, rank: rank)
            var unchanged = 0
            for pass in 0 ..< passes {
                if score == 0 || unchanged == 2 { break }
                let forward = pass.isMultiple(of: 2)
                let neighbors = forward ? earlier : later
                var changed = false
                for step in groups.indices {
                    let index = forward ? step : groups.count - 1 - step
                    let layer = groups[index]
                    guard layer.count > 1 else { continue }
                    let scores = layer.map { vertex in
                        let adjacent = neighbors[vertex]
                        let center = adjacent.isEmpty ? Double(rank[vertex]) : Double(adjacent.reduce(0) { $0 + rank[$1] }) / Double(adjacent.count)
                        return (vertex, center)
                    }
                    let next = ordered(scores.sorted { $0.1 < $1.1 }.map(\.0))
                    guard layer != next else { continue }
                    groups[index] = next
                    changed = true
                    for (slot, vertex) in next.enumerated() { rank[vertex] = slot }
                }
                unchanged = changed ? 0 : unchanged + 1
                guard changed else { continue }
                let candidate = crossings(groups, rank: rank)
                if candidate < score {
                    best = groups
                    score = candidate
                }
            }
            return best
        }

        // Count destination inversions in O(E log V + V) per sweep. Query a
        // source's whole batch before inserting it so shared ends never cross.
        private func crossings(_ groups: [[Int]], rank: [Int]) -> Int {
            var total = 0
            for (sources, destinations) in zip(groups, groups.dropFirst()) {
                var frequencies = Array(repeating: 0, count: destinations.count + 1)
                var seen = 0
                for source in sources {
                    for target in later[source] {
                        var index = rank[target] + 1
                        total += seen
                        while index > 0 {
                            total -= frequencies[index]
                            index &= index - 1
                        }
                    }
                    for target in later[source] {
                        var index = rank[target] + 1
                        seen += 1
                        while index < frequencies.count {
                            frequencies[index] += 1
                            index += index & -index
                        }
                    }
                }
            }
            return total
        }
    }
#endif
