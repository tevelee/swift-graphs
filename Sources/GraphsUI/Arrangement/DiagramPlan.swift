#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// The positions of all labels and lines.
    struct DiagramPlan: Sendable {
        struct Line: Sendable {
            var points: [CGPoint] = []
            var heading: CGVector?
            var isReversed = false
        }

        private(set) var size = CGSize.zero
        private(set) var centers: [CGPoint] = []
        private(set) var lines: [Line] = []
        /// The area of each layer in a layered arrangement.
        private(set) var layers: [CGRect] = []

        private init() {}

        /// Arranges the labels. In layers, they are in their regular positions until you call ``moved(_:)``.
        init(_ input: DiagramInput) {
            guard !input.sizes.isEmpty else { return }
            switch input.placement {
                case .layered(let options, let direction):
                    arrangeLayers(input, options, isHorizontal: direction.isHorizontal)
                    turn(to: direction)
                case .circular(let spacing):
                    arrange(input, centers: Self.circle(input.sizes, spacing: spacing), routes: [])
                case .fixed(let centers):
                    arrange(input, centers: centers, routes: [])
                case .custom(let custom):
                    let (centers, routes) = custom.place(input.sizes, input.links)
                    arrange(input, centers: centers, routes: routes)
            }
        }

        // MARK: - Layers

        /// Arranges everything from top to bottom. For a horizontal direction, heights take the place of widths.
        private mutating func arrangeLayers(_ input: DiagramInput, _ options: LayerOptions, isHorizontal: Bool) {
            let sizes = isHorizontal ? input.sizes.map { CGSize(width: $0.height, height: $0.width) } : input.sizes
            let links = input.links
            let lanes = Lanes(links)
            // A loop needs space next to its label. Reserve the same on the other side to keep the label in the center.
            var widths = sizes.map { Double($0.width) }
            for (vertex, count) in lanes.loops { widths[vertex] += Double(2 * Self.reach(ofLoop: count - 1)) }
            var graph = WeightedGraph<Int, Int>()
            for vertex in sizes.indices { graph[vertex] = () }
            for (index, link) in links.enumerated() { graph.addEdge(from: link.source, to: link.destination, value: index) }
            let drawing = graph.layeredDrawing(spacing: Double(options.spacing), layerSpacing: 1) { widths[$0] }

            // A layer is as high as its highest label. Lines are vertical inside a layer, and bend between two layers.
            size.width = CGFloat(drawing.width)
            for layer in drawing.layers {
                let height = layer.map { sizes[$0].height }.max() ?? 0
                layers.append(CGRect(x: 0, y: layers.isEmpty ? 0 : size.height + options.layerSpacing, width: size.width, height: height))
                size.height = layers[layers.count - 1].maxY
            }
            var layerNumbers = [Int](repeating: 0, count: sizes.count)
            for (number, layer) in drawing.layers.enumerated() { for vertex in layer { layerNumbers[vertex] = number } }
            centers = sizes.indices.map { vertex in
                let layer = layers[layerNumbers[vertex]]
                return CGPoint(x: drawing.positions[vertex]?.x ?? 0, y: layer.midY + options.alignment * (layer.height - sizes[vertex].height))
            }

            lines = links.map { _ in Line() }
            var stops = links.map { _ in [CGFloat]() }
            for route in drawing.routes {
                let index = graph[route.edge]
                lines[index].isReversed = route.isReversed
                let shift = lanes[index].offset(step: min(8, options.spacing / CGFloat(lanes[index].count)))
                stops[index] = route.points.map { CGFloat($0.x) + shift }
            }
            let ends = lineEnds(links, stops: stops, lanes: lanes, sizes: sizes, spreadsLines: options.spreadsLines)
            for (index, link) in links.enumerated() {
                guard !link.isLoop else {
                    lines[index].points = Self.loop(lanes[index], at: centers[link.source], size: sizes[link.source])
                    continue
                }
                // For a line that points up, everything happens in the opposite direction.
                let sign: CGFloat = lines[index].isReversed ? -1 : 1
                func exit(_ layer: Int) -> CGFloat { sign > 0 ? layers[layer].maxY : layers[layer].minY }
                func entry(_ layer: Int) -> CGFloat { sign > 0 ? layers[layer].minY : layers[layer].maxY }
                let (from, to) = (layerNumbers[link.source], layerNumbers[link.destination])
                let (startCenter, endCenter) = (centers[link.source], centers[link.destination])
                let positions = Self.straightened(
                    [startCenter.x + ends.start[index]] + stops[index].dropFirst().dropLast() + [endCenter.x + ends.end[index]],
                    tolerance: min(4, options.spacing / 8)
                )
                let (startX, endX) = (positions[0], positions[positions.count - 1])
                let startBorder = input.outlines[link.source].halfHeight(sizes[link.source], at: startX - startCenter.x)
                let endBorder = input.outlines[link.destination].halfHeight(sizes[link.destination], at: endX - endCenter.x)
                var points = [CGPoint(x: startX, y: startCenter.y + sign * startBorder), CGPoint(x: startX, y: exit(from))]
                for (offset, x) in positions.dropFirst().dropLast().enumerated() {
                    let layer = from + Int(sign) * (offset + 1)
                    points += [CGPoint(x: x, y: entry(layer)), CGPoint(x: x, y: exit(layer))]
                }
                points += [CGPoint(x: endX, y: entry(to)), CGPoint(x: endX, y: endCenter.y - sign * endBorder)]
                lines[index].points = points
                lines[index].heading = CGVector(dx: 0, dy: sign)
            }
        }

        /// Lines up bends that are almost above each other, so that long lines do not wiggle.
        private static func straightened(_ positions: [CGFloat], tolerance: CGFloat) -> [CGFloat] {
            var positions = positions
            let last = positions.count - 1
            if last == 1, abs(positions[0] - positions[1]) < tolerance {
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

        /// How far from the middle of its label each line starts and ends.
        private func lineEnds(
            _ links: [DiagramInput.Link],
            stops: [[CGFloat]],
            lanes: Lanes,
            sizes: [CGSize],
            spreadsLines: Bool
        ) -> (start: [CGFloat], end: [CGFloat]) {
            var starts = [CGFloat](repeating: 0, count: links.count)
            var ends = starts
            guard spreadsLines else {
                for (index, link) in links.enumerated() where !link.isLoop {
                    let width = min(sizes[link.source].width, sizes[link.destination].width) * 0.8
                    let shift = lanes[index].offset(step: min(8, width / CGFloat(lanes[index].count)))
                    (starts[index], ends[index]) = (shift, shift)
                }
                return (starts, ends)
            }
            struct End {
                let link: Int
                let isStart: Bool
                // The next position of the line. Lines to the same place keep their order at both ends.
                let next: CGFloat
            }
            var above = sizes.map { _ in [End]() }
            var below = above
            for (index, link) in links.enumerated() where !link.isLoop && stops[index].count > 1 {
                let start = End(link: index, isStart: true, next: stops[index][1])
                let end = End(link: index, isStart: false, next: stops[index][stops[index].count - 2])
                if lines[index].isReversed {
                    above[link.source].append(start)
                    below[link.destination].append(end)
                } else {
                    below[link.source].append(start)
                    above[link.destination].append(end)
                }
            }
            for side in [above, below] {
                for (vertex, side) in side.enumerated() {
                    let step = min(16, sizes[vertex].width * 0.8 / CGFloat(max(side.count, 1)))
                    for (rank, end) in side.sorted(by: { ($0.next, $0.link) < ($1.next, $1.link) }).enumerated() {
                        let shift = (CGFloat(rank) - CGFloat(side.count - 1) / 2) * step
                        if end.isStart { starts[end.link] = shift } else { ends[end.link] = shift }
                    }
                }
            }
            return (starts, ends)
        }

        /// Turns a plan from top to bottom into another direction.
        private mutating func turn(to direction: DiagramInput.Direction) {
            guard direction != .down else { return }
            let height = size.height
            func turned(_ point: CGPoint) -> CGPoint {
                switch direction {
                    case .down: point
                    case .up: CGPoint(x: point.x, y: height - point.y)
                    case .right: CGPoint(x: point.y, y: point.x)
                    case .left: CGPoint(x: height - point.y, y: point.x)
                }
            }
            func turned(_ vector: CGVector) -> CGVector {
                switch direction {
                    case .down: vector
                    case .up: CGVector(dx: vector.dx, dy: -vector.dy)
                    case .right: CGVector(dx: vector.dy, dy: vector.dx)
                    case .left: CGVector(dx: -vector.dy, dy: vector.dx)
                }
            }
            func turned(_ area: CGRect) -> CGRect {
                let (a, b) = (turned(area.origin), turned(CGPoint(x: area.maxX, y: area.maxY)))
                return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
            }
            if direction.isHorizontal { size = CGSize(width: size.height, height: size.width) }
            centers = centers.map(turned)
            layers = layers.map(turned)
            for index in lines.indices {
                lines[index].points = lines[index].points.map(turned)
                lines[index].heading = lines[index].heading.map(turned)
            }
        }

        /// Moves labels away from their layers. The ends of their lines come along, and the bends stay.
        func moved(_ input: DiagramInput) -> Self {
            guard !input.offsets.isEmpty, !centers.isEmpty else { return self }
            var plan = self
            plan.centers = zip(centers, input.offsets).map(+)
            for (index, link) in input.links.enumerated() {
                let count = lines[index].points.count
                for point in 0 ..< count {
                    if link.isLoop || point < 2 {
                        plan.lines[index].points[point] = lines[index].points[point] + input.offsets[link.source]
                    } else if point >= count - 2 {
                        plan.lines[index].points[point] = lines[index].points[point] + input.offsets[link.destination]
                    }
                }
            }
            return plan
        }

        // MARK: - Other positions

        private mutating func arrange(_ input: DiagramInput, centers: [CGPoint], routes: [[CGPoint]]) {
            let (sizes, lanes) = (input.sizes, Lanes(input.links))
            for (center, label) in zip(centers, sizes) {
                size.width = max(size.width, center.x + label.width / 2)
                size.height = max(size.height, center.y + label.height / 2)
            }
            for (vertex, count) in lanes.loops {
                size.width = max(size.width, centers[vertex].x + sizes[vertex].width / 2 + Self.reach(ofLoop: count - 1))
            }
            for point in routes.joined() {
                size.width = max(size.width, point.x)
                size.height = max(size.height, point.y)
            }
            let centers = input.offsets.isEmpty ? centers : zip(centers, input.offsets).map(+)
            self.centers = centers
            lines = input.links.enumerated().map { index, link in
                let start = (center: centers[link.source], size: sizes[link.source], outline: input.outlines[link.source])
                let end = (center: centers[link.destination], size: sizes[link.destination], outline: input.outlines[link.destination])
                guard !link.isLoop else { return Line(points: Self.loop(lanes[index], at: start.center, size: start.size)) }
                let bends = routes.isEmpty ? [] : routes[index]
                // Lines between the same labels are parallel. Measure the shift in one direction for both ways.
                let distance = start.center.distance(to: end.center)
                var side = CGSize.zero
                if bends.isEmpty, distance > 0, lanes[index].count > 1 {
                    let across = CGSize(width: (start.center.y - end.center.y) / distance, height: (end.center.x - start.center.x) / distance)
                    // All of them have to fit on the smaller label.
                    let room = [start, end].map { label in
                        label.outline.border(label.size, from: .zero, toward: label.center + across, center: label.center).distance(to: label.center)
                    }
                    let step = min(8, 1.6 * min(room[0], room[1]) / CGFloat(lanes[index].count))
                    let shift = lanes[index].offset(step: step) * (lanes[index].isForward ? 1 : -1)
                    side = CGSize(width: across.width * shift, height: across.height * shift)
                }
                let first = start.outline.border(start.size, from: side, toward: bends.first ?? end.center + side, center: start.center)
                let last = end.outline.border(end.size, from: side, toward: bends.last ?? start.center + side, center: end.center)
                // If the labels touch, there is nothing to draw.
                let ahead = (last.x - first.x) * (end.center.x - start.center.x) + (last.y - first.y) * (end.center.y - start.center.y)
                if bends.isEmpty, ahead <= 0 { return Line() }
                return Line(points: [first] + bends + [last])
            }
        }

        private static func circle(_ sizes: [CGSize], spacing: CGFloat) -> [CGPoint] {
            let step = 2 * CGFloat.pi / CGFloat(sizes.count)
            // Two labels cannot overlap if their centers are farther apart than half of both diagonals.
            let diagonals = sizes.map { hypot($0.width, $0.height) }
            var distance: CGFloat = 0
            for (index, diagonal) in diagonals.enumerated() {
                let next = diagonals[(index + 1) % diagonals.count]
                distance = max(distance, (diagonal + next) / 2 + spacing)
            }
            let radius = sizes.count > 1 ? distance / (2 * sin(step / 2)) : 0
            let centers = sizes.indices.map { index -> CGPoint in
                let angle = step * CGFloat(index)
                return CGPoint(x: radius * sin(angle), y: -radius * cos(angle))
            }
            let left = zip(centers, sizes).map { $0.x - $1.width / 2 }.min() ?? 0
            let top = zip(centers, sizes).map { $0.y - $1.height / 2 }.min() ?? 0
            return centers.map { $0 + CGSize(width: -left, height: -top) }
        }

        // MARK: - Loops

        /// How far a loop extends from its label. Several loops at one vertex enclose each other.
        private static func reach(ofLoop index: Int) -> CGFloat { 16 + 8 * CGFloat(index) }

        /// The corners of a line that leaves the label on the right and returns below.
        private static func loop(_ lane: Lanes.Lane, at center: CGPoint, size: CGSize) -> [CGPoint] {
            // The arrowhead extends below the line by about four points.
            let space = max(2, size.height / 2 - 5) * CGFloat(lane.index + 1) / CGFloat(lane.count)
            let opening = min(8 + 4 * CGFloat(lane.index), space)
            let edge = center.x + size.width / 2
            let end = edge + reach(ofLoop: lane.index) - 2
            return [
                CGPoint(x: edge, y: center.y - opening), CGPoint(x: end, y: center.y - opening),
                CGPoint(x: end, y: center.y + opening), CGPoint(x: edge, y: center.y + opening),
            ]
        }
    }

    /// Keeps the latest plan. SwiftUI asks for it several times per update, and may do so from any thread.
    final class DiagramPlanner: @unchecked Sendable {
        private let arrange: @Sendable (DiagramInput) -> DiagramPlan
        private let lock = NSLock()
        private var latest: (input: DiagramInput, plan: DiagramPlan)?
        /// The latest layers with every label in its regular position.
        private var regular: (input: DiagramInput, plan: DiagramPlan)?

        init(arrange: @escaping @Sendable (DiagramInput) -> DiagramPlan = { DiagramPlan($0) }) { self.arrange = arrange }

        func plan(for input: DiagramInput) -> DiagramPlan {
            lock.lock()
            defer { lock.unlock() }
            if let latest, latest.input == input { return latest.plan }
            let plan: DiagramPlan
            if case .layered = input.placement {
                // While someone drags a label, only the offsets change. The layers are the expensive part, so keep them.
                var still = input
                still.offsets = []
                let layers = regular.flatMap { $0.input == still ? $0.plan : nil } ?? arrange(still)
                regular = (still, layers)
                plan = layers.moved(input)
            } else {
                plan = arrange(input)
            }
            latest = (input, plan)
            return plan
        }
    }
#endif
