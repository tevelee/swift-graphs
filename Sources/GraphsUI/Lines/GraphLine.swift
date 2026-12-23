#if canImport(SwiftUI)
    import SwiftUI

    /// How a ``GraphLine`` gets from one label to the other.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphLineRouting: Hashable, Sendable {
        enum Kind: Hashable, Sendable {
            case curved, straight
            case stepped(cornerRadius: CGFloat)
            case arc(bend: CGFloat)
        }

        let kind: Kind

        /// Smooth curves. In a layered diagram, they leave and enter the labels at a right angle.
        public static var curved: Self { .init(kind: .curved) }

        /// Straight lines, with a corner where the line goes around a label.
        public static var straight: Self { .init(kind: .straight) }

        /// Horizontal and vertical lines.
        ///
        /// - Parameter cornerRadius: The radius of the corners. Pass zero for sharp corners.
        /// - Returns: A route of horizontal and vertical lines.
        public static func stepped(cornerRadius: CGFloat = 8) -> Self { .init(kind: .stepped(cornerRadius: cornerRadius)) }

        /// A single arc, which does not go around labels. It suits circles and maps.
        ///
        /// - Parameter bend: How far the arc is from a straight line, as a share of the distance. Negative values bend to the other side.
        /// - Returns: A route along an arc.
        public static func arc(bend: CGFloat = 0.15) -> Self { .init(kind: .arc(bend: bend)) }
    }

    /// The line of an edge in a ``GraphDiagram``. A ``GraphEdgeStyle`` draws it.
    ///
    /// Change its route and arrowheads, then draw it like any other shape:
    ///
    /// ```swift
    /// configuration.line
    ///     .routing(.stepped())
    ///     .arrowhead(.triangle())
    ///     .drawn(with: .blue, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
    /// ```
    ///
    /// The shape has the size of the whole diagram. That lets you put any view on the line:
    ///
    /// ```swift
    /// Image(systemName: "airplane")
    ///     .rotationEffect(line.angle(at: 0.5))
    ///     .position(line.point(at: 0.5))
    /// ```
    ///
    /// When the diagram changes in an animation, the line moves along with the labels.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphLine: Shape {
        /// An end of a line.
        public enum End: Hashable, Sendable {
            case source, destination
        }

        private var points: Points
        /// The direction in which the line leaves and enters labels, or nil if it takes the shortest way.
        private let heading: CGVector?
        private let isLoop: Bool

        private var routing = GraphLineRouting.curved
        private var gap: CGFloat = 0
        private var sourceArrowhead: GraphArrowhead?
        private var destinationArrowhead: GraphArrowhead?

        init(points: [CGPoint], heading: CGVector?, isLoop: Bool, arrowhead: GraphArrowhead?) {
            self.points = Points(points)
            self.heading = heading
            self.isLoop = isLoop
            destinationArrowhead = arrowhead
        }

        // MARK: Appearance

        /// Changes how the line gets from one label to the other.
        public func routing(_ routing: GraphLineRouting) -> Self {
            var line = self
            line.routing = routing
            return line
        }

        /// Changes the arrowhead at one end. Pass nil to remove it.
        ///
        /// By default, a line has an open arrowhead at the destination, and none in an undirected graph.
        public func arrowhead(_ arrowhead: GraphArrowhead?, at end: End = .destination) -> Self {
            var line = self
            switch end {
                case .source: line.sourceArrowhead = arrowhead
                case .destination: line.destinationArrowhead = arrowhead
            }
            return line
        }

        /// The arrowhead at one end, or nil if there is none.
        public func arrowhead(at end: End) -> GraphArrowhead? { end == .source ? sourceArrowhead : destinationArrowhead }

        /// Leaves some space between the line and the labels.
        public func gap(_ gap: CGFloat) -> Self {
            var line = self
            line.gap = gap
            return line
        }

        /// Draws the line, and fills solid arrowheads. Dashes affect the line only.
        ///
        /// Use `stroke` instead to draw the outline of everything in one go.
        ///
        /// - Parameters:
        ///   - content: The color or gradient.
        ///   - style: The width, dashes and ends of the line.
        /// - Returns: A view of the line and its arrowheads.
        public func drawn(with content: some ShapeStyle, style: StrokeStyle = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)) -> some View {
            var solid = style
            solid.dash = []
            return ZStack {
                GraphLinePart(line: self, part: .line).stroke(content, style: style)
                GraphLinePart(line: self, part: .openArrowheads).stroke(content, style: solid)
                GraphLinePart(line: self, part: .filledArrowheads).fill(content)
            }
        }

        // MARK: Positions

        /// The length of the line in points.
        public var length: CGFloat { chain.length }

        /// The point halfway along the line.
        public var midpoint: CGPoint { point(at: 0.5) }

        /// A point on the line.
        ///
        /// - Parameter share: The position, from 0 at the source to 1 at the destination.
        /// - Returns: The point, measured from the top left corner of the diagram.
        public func point(at share: CGFloat) -> CGPoint {
            let chain = chain
            return chain.point(at: chain.length * min(max(share, 0), 1)) ?? points.values.first ?? .zero
        }

        /// The direction of the line at a point, clockwise. It is zero if the line runs to the right.
        ///
        /// - Parameter share: The position, from 0 at the source to 1 at the destination.
        /// - Returns: The angle, for example for `rotationEffect(_:)`.
        public func angle(at share: CGFloat) -> Angle {
            let chain = chain
            return .radians(chain.angle(at: chain.length * min(max(share, 0), 1)) ?? 0)
        }

        // MARK: Shape

        public var animatableData: Points {
            get { points }
            set { points = newValue }
        }

        public func path(in _: CGRect) -> Path {
            var path = GraphLinePart(line: self, part: .line).path(in: .zero)
            path.addPath(GraphLinePart(line: self, part: .openArrowheads).path(in: .zero))
            path.addPath(GraphLinePart(line: self, part: .filledArrowheads).path(in: .zero))
            return path
        }

        fileprivate func path(of part: GraphLinePart.Part) -> Path {
            let chain = chain.trimmed(start: gap, end: gap)
            if part == .line {
                return chain.trimmed(start: sourceArrowhead?.lineInset ?? 0, end: destinationArrowhead?.lineInset ?? 0).path
            }
            var path = Path()
            func add(_ arrowhead: GraphArrowhead?, at distance: CGFloat, turn: CGFloat) {
                guard let arrowhead, arrowhead.isFilled == (part == .filledArrowheads),
                    let tip = chain.point(at: distance), let angle = chain.angle(at: distance)
                else { return }
                path.addPath(arrowhead.path, transform: CGAffineTransform(translationX: tip.x, y: tip.y).rotated(by: angle + turn))
            }
            add(sourceArrowhead, at: 0, turn: .pi)
            add(destinationArrowhead, at: chain.length, turn: 0)
            return path
        }

        /// The points of a line as a vector, so that SwiftUI can compute the lines between two others.
        public struct Points: VectorArithmetic, Sendable {
            fileprivate var values: [CGPoint]

            fileprivate init(_ values: [CGPoint]) { self.values = values }

            public static var zero: Self { .init([]) }

            public static func + (lhs: Self, rhs: Self) -> Self { combine(lhs, rhs) { $0 + $1 } }

            public static func - (lhs: Self, rhs: Self) -> Self { combine(lhs, rhs) { $0 - $1 } }

            public mutating func scale(by factor: Double) {
                values = values.map { CGPoint(x: $0.x * factor, y: $0.y * factor) }
            }

            public var magnitudeSquared: Double { values.reduce(0) { $0 + Double($1.x * $1.x + $1.y * $1.y) } }

            // The line with fewer bends repeats its last point. The new bends grow out of it during an animation.
            private static func combine(_ lhs: Self, _ rhs: Self, _ operation: (CGFloat, CGFloat) -> CGFloat) -> Self {
                .init(
                    (0 ..< max(lhs.values.count, rhs.values.count)).map { index in
                        let a = index < lhs.values.count ? lhs.values[index] : lhs.values.last ?? .zero
                        let b = index < rhs.values.count ? rhs.values[index] : rhs.values.last ?? .zero
                        return CGPoint(x: operation(a.x, b.x), y: operation(a.y, b.y))
                    }
                )
            }
        }
    }

    // MARK: - Routes

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLine {
        private var chain: CurveChain {
            let points = points.values
            guard let first = points.first, let last = points.last, points.count > 1 else { return CurveChain([]) }
            if isLoop { return loop(points) }
            let steps = zip(points, points.dropFirst())
            switch routing.kind {
                case .straight: return CurveChain(corners: points)
                case .arc(let bend):
                    // A quadratic curve gets halfway to its control point, and a cubic curve has its own at two thirds of the way there.
                    let side = CGSize(width: (last.y - first.y) * 2 * bend, height: (first.x - last.x) * 2 * bend)
                    let control = first.toward(last, 0.5) + side
                    return CurveChain([.init(first, first.toward(control, 2 / 3), last.toward(control, 2 / 3), last)])
                case .stepped(let radius):
                    let corners = steps.flatMap { start, end in
                        let across = heading.map { $0.dx != 0 } ?? (abs(end.x - start.x) > abs(end.y - start.y))
                        let middle = start.toward(end, 0.5)
                        return across
                            ? [start, CGPoint(x: middle.x, y: start.y), CGPoint(x: middle.x, y: end.y), end]
                            : [start, CGPoint(x: start.x, y: middle.y), CGPoint(x: end.x, y: middle.y), end]
                    }
                    return CurveChain(corners: corners, radius: radius)
                case .curved:
                    guard let heading else { return CurveChain(smoothCurves(points)) }
                    return CurveChain(
                        steps.map { start, end in
                            // If someone moved the destination in front of the source, the line still leaves and enters on the usual sides.
                            let ahead = (end.x - start.x) * heading.dx + (end.y - start.y) * heading.dy
                            let pull = ahead > 0 ? ahead / 2 : min(40, -ahead / 2)
                            let step = CGSize(width: heading.dx * pull, height: heading.dy * pull)
                            return .init(start, start + step, end + CGSize(width: -step.width, height: -step.height), end)
                        }
                    )
            }
        }

        /// Passes through all points without corners (Catmull and Rom).
        private func smoothCurves(_ points: [CGPoint]) -> [CurveChain.Curve] {
            func slope(_ index: Int) -> CGSize {
                let (before, after) = (points[max(index - 1, 0)], points[min(index + 1, points.count - 1)])
                let share: CGFloat = index == 0 || index == points.count - 1 ? 1 / 3 : 1 / 6
                return CGSize(width: (after.x - before.x) * share, height: (after.y - before.y) * share)
            }
            return (1 ..< points.count).map { index in
                let (start, end) = (slope(index - 1), slope(index))
                return .init(points[index - 1], points[index - 1] + start, points[index] + CGSize(width: -end.width, height: -end.height), points[index])
            }
        }

        /// A loop has four corners: two on the label, and two away from it.
        private func loop(_ corners: [CGPoint]) -> CurveChain {
            guard corners.count == 4 else { return CurveChain(corners: corners) }
            switch routing.kind {
                case .straight: return CurveChain(corners: corners)
                case .stepped(let radius): return CurveChain(corners: corners, radius: radius)
                // A curve gets three quarters of the way to its control points.
                case .curved, .arc:
                    return CurveChain([.init(corners[0], corners[0].toward(corners[1], 4 / 3), corners[3].toward(corners[2], 4 / 3), corners[3])])
            }
        }
    }

    /// A line without its arrowheads, or the other way around.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct GraphLinePart: Shape {
        enum Part { case line, openArrowheads, filledArrowheads }

        var line: GraphLine
        let part: Part

        var animatableData: GraphLine.Points {
            get { line.animatableData }
            set { line.animatableData = newValue }
        }

        func path(in _: CGRect) -> Path { line.path(of: part) }
    }
#endif
