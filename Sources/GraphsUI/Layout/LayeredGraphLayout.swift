#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// Puts each vertex below everything that leads to it, or on another side of your choice.
    ///
    /// Use it for dependencies, workflows and family trees. An edge that closes a cycle points the other way. The vertices keep their distance
    /// whatever size they have, and long edges go around the vertices they pass.
    ///
    /// ``GraphProxy/areas`` contains the layers.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct LayeredGraphLayout: GraphLayout, Hashable {
        /// Where a vertex goes if another one in its layer is larger.
        public struct Alignment: Hashable, Sendable {
            /// The position in the layer, from 0 next to the previous layer to 1 next to the following one.
            public var position: CGFloat

            /// Creates an alignment between the two sides of a layer.
            ///
            /// - Parameter position: The position in the layer, from 0 next to the previous layer to 1 next to the following one.
            public init(position: CGFloat) { self.position = position }

            /// Next to the previous layer.
            public static var start: Self { .init(position: 0) }
            /// In the middle of the layer.
            public static var center: Self { .init(position: 0.5) }
            /// Next to the following layer.
            public static var end: Self { .init(position: 1) }
        }

        /// The side to which the edges point. Leading and trailing follow the reading direction.
        public var edge: Edge

        /// The space between neighbors in a layer.
        public var spacing: CGFloat

        /// The space between two layers. The lines and arrowheads need some of it.
        public var layerSpacing: CGFloat

        /// Where a vertex goes if another one in its layer is larger.
        public var alignment: Alignment

        /// Whether lines meet a vertex next to each other, in the order of the vertices at the other end, rather than all in the middle.
        public var spreadsLines: Bool

        /// Creates a layout in layers.
        ///
        /// - Parameters:
        ///   - edge: The side to which the edges point. Leading and trailing follow the reading direction.
        ///   - spacing: The space between neighbors in a layer.
        ///   - layerSpacing: The space between two layers. The lines and arrowheads need some of it.
        ///   - alignment: Where a vertex goes if another one in its layer is larger.
        ///   - spreadsLines: Whether lines meet a vertex next to each other, rather than all in the middle.
        public init(
            toward edge: Edge = .bottom,
            spacing: CGFloat = 24,
            layerSpacing: CGFloat = 48,
            alignment: Alignment = .center,
            spreadsLines: Bool = false
        ) {
            precondition(spacing >= 0 && layerSpacing >= 0, "The spacing cannot be negative")
            self.edge = edge
            self.spacing = spacing
            self.layerSpacing = layerSpacing
            self.alignment = alignment
            self.spreadsLines = spreadsLines
        }

        public func arrange(_ placement: inout GraphPlacement) {
            guard !placement.vertices.isEmpty else { return }
            let isMirrored = placement.layoutDirection == .rightToLeft
            let side: Edge
            switch edge {
                case .leading: side = isMirrored ? .trailing : .leading
                case .trailing: side = isMirrored ? .leading : .trailing
                case .top, .bottom: side = edge
            }
            LayeredDraft(self, placement, isHorizontal: side == .leading || side == .trailing).apply(to: &placement, turnedTo: side)
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLayout where Self == LayeredGraphLayout {
        /// Puts each vertex below everything that leads to it.
        public static var layered: Self { .init() }

        /// Puts each vertex below everything that leads to it, or on another side of your choice.
        ///
        /// - Parameters:
        ///   - edge: The side to which the edges point. Leading and trailing follow the reading direction.
        ///   - spacing: The space between neighbors in a layer.
        ///   - layerSpacing: The space between two layers. The lines and arrowheads need some of it.
        ///   - alignment: Where a vertex goes if another one in its layer is larger.
        ///   - spreadsLines: Whether lines meet a vertex next to each other, rather than all in the middle.
        /// - Returns: A layout in layers.
        public static func layered(
            toward edge: Edge = .bottom,
            spacing: CGFloat = 24,
            layerSpacing: CGFloat = 48,
            alignment: LayeredGraphLayout.Alignment = .center,
            spreadsLines: Bool = false
        ) -> Self {
            .init(toward: edge, spacing: spacing, layerSpacing: layerSpacing, alignment: alignment, spreadsLines: spreadsLines)
        }
    }

    /// Layers from top to bottom. For a horizontal direction, heights take the place of widths, and the result is turned at the end.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct LayeredDraft {
        private var size = CGSize.zero
        private var centers: [CGPoint] = []
        private var routes: [GraphRoute] = []
        private var layers: [CGRect] = []

        init(_ layout: LayeredGraphLayout, _ placement: GraphPlacement, isHorizontal: Bool) {
            let sizes = placement.vertices.map { isHorizontal ? CGSize(width: $0.size.height, height: $0.size.width) : $0.size }
            let edges = placement.edges
            // A loop needs space next to its vertex. Reserve the same on the other side to keep the vertex in the center.
            var widths = sizes.map { Double($0.width) }
            for edge in edges where edge.isLoop && edge.parallelIndex == edge.parallelCount - 1 { widths[edge.source.index] += Double(2 * edge.loopReach) }
            var graph = WeightedGraph<Int, Int>()
            for vertex in sizes.indices { graph[vertex] = () }
            for edge in edges { graph.addEdge(from: edge.source.index, to: edge.destination.index, value: edge.index) }
            let drawing = graph.layeredDrawing(spacing: Double(layout.spacing), layerSpacing: 1) { widths[$0] }

            // A layer is as high as its highest vertex. Lines are vertical inside a layer, and bend between two layers.
            size.width = CGFloat(drawing.width)
            var layerNumbers = [Int](repeating: 0, count: sizes.count)
            for (number, layer) in drawing.layers.enumerated() {
                let height = layer.map { sizes[$0].height }.max() ?? 0
                layers.append(CGRect(x: 0, y: number == 0 ? 0 : size.height + layout.layerSpacing, width: size.width, height: height))
                size.height = layers[number].maxY
                for vertex in layer { layerNumbers[vertex] = number }
            }
            let shift = layout.alignment.position - 0.5
            centers = sizes.indices.map { vertex in
                let layer = layers[layerNumbers[vertex]]
                return CGPoint(x: drawing.positions[vertex]?.x ?? 0, y: layer.midY + shift * (layer.height - sizes[vertex].height))
            }

            // Loops leave on the side.
            routes = edges.map { _ in GraphRoute(from: .init(side: .trailing)) }
            var stops = edges.map { _ in [CGFloat]() }
            for route in drawing.routes {
                let number = graph[route.edge]
                routes[number].isReversed = route.isReversed
                let shift = Self.shift(of: edges[number], step: 8, space: layout.spacing)
                stops[number] = route.points.map { CGFloat($0.x) + shift }
            }
            let ends = lineEnds(edges, stops: stops, sizes: sizes, spreadsLines: layout.spreadsLines)
            for edge in edges where !edge.isLoop {
                let (source, destination) = (edge.source.index, edge.destination.index)
                // For a line that points up, everything happens in the opposite direction.
                let isReversed = routes[edge.index].isReversed
                func exit(_ layer: Int) -> CGFloat { isReversed ? layers[layer].minY : layers[layer].maxY }
                func entry(_ layer: Int) -> CGFloat { isReversed ? layers[layer].maxY : layers[layer].minY }
                let positions = Self.straightened(
                    [centers[source].x + ends.start[edge.index]] + stops[edge.index].dropFirst().dropLast()
                        + [centers[destination].x + ends.end[edge.index]],
                    tolerance: min(4, layout.spacing / 8),
                    narrowest: min(sizes[source].width, sizes[destination].width)
                )
                var points: [CGPoint] = []
                for (offset, x) in positions.dropFirst().dropLast().enumerated() {
                    let layer = layerNumbers[source] + (isReversed ? -1 : 1) * (offset + 1)
                    points += [CGPoint(x: x, y: entry(layer)), CGPoint(x: x, y: exit(layer))]
                }
                routes[edge.index].points = points
                routes[edge.index].source = .init(
                    side: isReversed ? .top : .bottom,
                    offset: positions[0] - centers[source].x,
                    length: abs(exit(layerNumbers[source]) - centers[source].y)
                )
                routes[edge.index].destination = .init(
                    side: isReversed ? .bottom : .top,
                    offset: positions[positions.count - 1] - centers[destination].x,
                    length: abs(entry(layerNumbers[destination]) - centers[destination].y)
                )
            }
        }

        /// How far an edge moves to the side, so that the edges between two vertices share some space.
        private static func shift(of edge: GraphPlacement.Edge, step: CGFloat, space: CGFloat) -> CGFloat {
            (CGFloat(edge.parallelIndex) - CGFloat(edge.parallelCount - 1) / 2) * min(step, space / CGFloat(edge.parallelCount))
        }

        /// How far from the middle of its vertex each line starts and ends.
        private func lineEnds(
            _ edges: [GraphPlacement.Edge],
            stops: [[CGFloat]],
            sizes: [CGSize],
            spreadsLines: Bool
        ) -> (start: [CGFloat], end: [CGFloat]) {
            var starts = [CGFloat](repeating: 0, count: edges.count)
            var ends = starts
            guard spreadsLines else {
                for edge in edges where !edge.isLoop {
                    let width = min(sizes[edge.source.index].width, sizes[edge.destination.index].width) * 0.8
                    let shift = Self.shift(of: edge, step: 8, space: width)
                    (starts[edge.index], ends[edge.index]) = (shift, shift)
                }
                return (starts, ends)
            }
            struct End {
                let edge: Int
                let isStart: Bool
                // The next position of the line. Lines to the same place keep their order at both ends.
                let next: CGFloat
            }
            var above = sizes.map { _ in [End]() }
            var below = above
            for edge in edges where !edge.isLoop && stops[edge.index].count > 1 {
                let stops = stops[edge.index]
                let start = End(edge: edge.index, isStart: true, next: stops[1])
                let end = End(edge: edge.index, isStart: false, next: stops[stops.count - 2])
                if routes[edge.index].isReversed {
                    above[edge.source.index].append(start)
                    below[edge.destination.index].append(end)
                } else {
                    below[edge.source.index].append(start)
                    above[edge.destination.index].append(end)
                }
            }
            for side in [above, below] {
                for (vertex, side) in side.enumerated() {
                    let step = min(16, sizes[vertex].width * 0.8 / CGFloat(max(side.count, 1)))
                    for (rank, end) in side.sorted(by: { ($0.next, $0.edge) < ($1.next, $1.edge) }).enumerated() {
                        let shift = (CGFloat(rank) - CGFloat(side.count - 1) / 2) * step
                        if end.isStart { starts[end.edge] = shift } else { ends[end.edge] = shift }
                    }
                }
            }
            return (starts, ends)
        }

        /// Lines up bends that are almost above each other, so that long lines do not wiggle.
        private static func straightened(_ positions: [CGFloat], tolerance: CGFloat, narrowest: CGFloat) -> [CGFloat] {
            var positions = positions
            let last = positions.count - 1
            if last == 1 {
                // Both ends move, and have to stay on their vertices.
                guard abs(positions[0] - positions[1]) < min(tolerance, narrowest / 5) else { return positions }
                let middle = (positions[0] + positions[1]) / 2
                return [middle, middle]
            }
            for index in 1 ..< max(last, 1) where abs(positions[index] - positions[index - 1]) < tolerance { positions[index] = positions[index - 1] }
            // The end of a line has a fixed place, too. Move the bends before it, except for those that line up with the start.
            for index in stride(from: last - 1, to: 0, by: -1) {
                guard positions[index] != positions[0], abs(positions[index] - positions[index + 1]) < tolerance else { break }
                positions[index] = positions[index + 1]
            }
            return positions
        }

        /// Turns the draft from top to bottom into another direction, and puts it in place.
        func apply(to placement: inout GraphPlacement, turnedTo side: Edge) {
            let height = size.height
            func turned(_ point: CGPoint) -> CGPoint {
                switch side {
                    case .bottom: point
                    case .top: CGPoint(x: point.x, y: height - point.y)
                    case .trailing: CGPoint(x: point.y, y: point.x)
                    case .leading: CGPoint(x: height - point.y, y: point.x)
                }
            }
            func turned(_ end: GraphRoute.End) -> GraphRoute.End {
                var end = end
                switch (side, end.side) {
                    case (.top, .bottom?), (.leading, .top?): end.side = side == .top ? .top : .trailing
                    case (.top, .top?), (.trailing, .trailing?), (.leading, .trailing?): end.side = .bottom
                    case (.trailing, .bottom?): end.side = .trailing
                    case (.trailing, .top?), (.leading, .bottom?): end.side = .leading
                    default: break
                }
                return end
            }
            placement.size = side == .top || side == .bottom ? size : CGSize(width: size.height, height: size.width)
            placement.areas = layers.map { layer in
                let (a, b) = (turned(layer.origin), turned(CGPoint(x: layer.maxX, y: layer.maxY)))
                return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
            }
            for vertex in placement.vertices { placement.place(vertex, at: turned(centers[vertex.index])) }
            for edge in placement.edges {
                var route = routes[edge.index]
                route.points = route.points.map(turned)
                (route.source, route.destination) = (turned(route.source), turned(route.destination))
                placement.route(edge, along: route)
            }
        }
    }
#endif
