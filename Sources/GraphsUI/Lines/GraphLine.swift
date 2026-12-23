#if canImport(SwiftUI)
    import SwiftUI

    /// The line of an edge in a ``GraphDiagram``. A ``GraphEdgeStyle`` draws it.
    ///
    /// Change its ``GraphLineRouting`` and arrowheads, then draw it like any other shape:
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
    /// When the diagram changes in an animation, the line moves along with the vertices.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphLine: Shape {
        /// An end of a line.
        public enum End: Hashable, Sendable {
            case source, destination
        }

        private var points: Points
        /// The direction of the line at each point, or nil if any will do.
        private let directions: [CGVector?]
        private let isLoop: Bool

        private var routing: any GraphLineRouting = CurvedGraphLineRouting()
        private var gap: CGFloat = 0
        private var sourceArrowhead: GraphArrowhead?
        private var destinationArrowhead: GraphArrowhead?

        init(points: [CGPoint], directions: [CGVector?], isLoop: Bool = false, arrowhead: GraphArrowhead?) {
            self.points = Points(points)
            self.directions = directions
            self.isLoop = isLoop
            destinationArrowhead = arrowhead
        }

        // MARK: Appearance

        /// Changes how the line gets from one vertex to the other.
        public func routing(_ routing: some GraphLineRouting) -> Self {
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

        /// Leaves some space between the line and the vertices.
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

        private var chain: CurveChain {
            var stops: [CGPoint] = []
            var headings: [CGVector?] = []
            for (index, point) in points.values.enumerated() where (stops.last?.distance(to: point) ?? 1) > 0.001 {
                stops.append(point)
                // In an animation, there can be more points than the line has at the end.
                headings.append(directions[min(index, directions.count - 1)])
            }
            // Vertices that touch leave no room for a line.
            guard stops.count > 1 else { return CurveChain([]) }
            return CurveChain(routing.path(for: .init(points: stops, directions: headings, isLoop: isLoop)))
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
