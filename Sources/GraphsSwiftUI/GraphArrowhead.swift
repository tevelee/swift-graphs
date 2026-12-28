#if canImport(SwiftUI)
    import SwiftUI

    /// A directed edge's endpoint decoration. Copies share an identity. Each initializer
    /// creates a distinct decoration, so store reusable shapes as static constants.
    public struct GraphArrowhead: Sendable, Hashable, CaseIterable {
        private let id = UUID()
        private let shaftEnd: CGFloat
        private let draw: @Sendable (CGRect) -> Path

        /// Creates a right-facing decoration. The diagram sizes and rotates it to follow the edge.
        ///
        /// - Parameters:
        ///   - shaftEnd: Where the line stops along the horizontal centerline, from 0
        ///     at the leading edge to 1 at the tip. Values are clamped to this range.
        ///   - path: Draw in the supplied square, in points, with the tip at the
        ///     right edge. The diagram fills the path with the edge color. Return
        ///     a stroked path for an outline.
        public init(shaftEnd: CGFloat = 0, path: @escaping @Sendable (CGRect) -> Path) {
            self.shaftEnd = min(1, max(0, shaftEnd))
            draw = path
        }

        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }

        /// A solid triangle.
        public static let filled = Self { rect in
            var path = Path()
            path.move(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.closeSubpath()
            return path
        }

        /// A triangle outline pointing to the superclass in a UML inheritance relationship.
        public static let hollowTriangle = filled.outlined()

        /// Two thin strokes.
        public static let open = Self(shaftEnd: 1) { rect in
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            return path.strokedPath(StrokeStyle(lineWidth: min(1.6, rect.width / 4), lineCap: .round, lineJoin: .round))
        }

        /// A notched triangle.
        public static let chevron = Self(shaftEnd: 1 / 3) { rect in
            var path = Path()
            path.move(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width / 3, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.closeSubpath()
            return path
        }

        /// A solid diamond.
        public static let diamond = Self { rect in
            var path = Path()
            path.move(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.closeSubpath()
            return path
        }

        /// A diamond outline marking the whole in a UML aggregation.
        public static let hollowDiamond = diamond.outlined()

        /// A solid dot.
        public static let circle = Self { Path(ellipseIn: $0) }

        /// A circle outline, as in UML notation for a provided interface.
        public static let hollowCircle = circle.outlined()

        /// A semicircular socket opening toward the destination, as in UML notation for a required interface.
        public static let halfCircle = Self(shaftEnd: 0.5) { rect in
            var path = Path()
            path.addRelativeArc(center: CGPoint(x: rect.maxX, y: rect.midY), radius: rect.width / 2, startAngle: .degrees(90), delta: .degrees(180))
            return path
        }.outlined()

        /// Leave the entire connection visible.
        public static let none = Self(shaftEnd: 1) { _ in Path() }

        /// The built-in decorations in picker order. Custom values are not registered here.
        public static let allCases: [Self] = [.filled, .hollowTriangle, .open, .chevron, .diamond, .hollowDiamond, .circle, .hollowCircle, .halfCircle, .none]

        private func outlined() -> Self {
            Self(shaftEnd: shaftEnd) { rect in
                let width = min(1.6, rect.width / 5)
                let path = draw(rect.insetBy(dx: width / 2, dy: width / 2))
                return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
        }

        func join(tip: CGPoint, base: CGPoint) -> CGPoint {
            if shaftEnd == 1 { return tip }
            return CGPoint(x: base.x + (tip.x - base.x) * shaftEnd, y: base.y + (tip.y - base.y) * shaftEnd)
        }

        func path(tip: CGPoint, base: CGPoint) -> Path {
            let dx = tip.x - base.x
            let dy = tip.y - base.y
            let length = hypot(dx, dy)
            guard length > 0 else { return Path() }
            // Rotate the square so the midpoint of its left edge lands on the base.
            let transform = CGAffineTransform(a: dx / length, b: dy / length, c: -dy / length, d: dx / length, tx: base.x + dy / 2, ty: base.y - dx / 2)
            return draw(CGRect(x: 0, y: 0, width: length, height: length)).applying(transform)
        }
    }
#endif
