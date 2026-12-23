#if canImport(SwiftUI)
    import SwiftUI

    /// The mark at the end of a ``GraphLine``.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphArrowhead: Equatable, Sendable {
        let path: Path
        let lineInset: CGFloat
        let isFilled: Bool

        /// Creates an arrowhead from a path.
        ///
        /// The tip of the arrowhead is at zero, and the line arrives from the left. The path turns with the line.
        ///
        /// - Parameters:
        ///   - path: The outline of the arrowhead.
        ///   - lineInset: Where the line stops, measured from the tip. Use the length of the arrowhead if the line should not show inside.
        ///   - isFilled: Whether ``GraphLine/drawn(with:style:)`` fills the path. It strokes the path otherwise.
        public init(path: Path, lineInset: CGFloat = 0, isFilled: Bool = true) {
            self.path = path
            self.lineInset = lineInset
            self.isFilled = isFilled
        }

        private init(_ corners: [CGPoint], isClosed: Bool, lineInset: CGFloat = 0) {
            var path = Path()
            path.addLines(corners)
            if isClosed { path.closeSubpath() }
            self.init(path: path, lineInset: lineInset, isFilled: isClosed)
        }

        /// Two strokes that meet at the tip.
        public static func open(length: CGFloat = 6, width: CGFloat = 6) -> Self {
            Self([CGPoint(x: -length, y: -width / 2), .zero, CGPoint(x: -length, y: width / 2)], isClosed: false)
        }

        /// A triangle with its tip at the end of the line.
        public static func triangle(length: CGFloat = 9, width: CGFloat = 8) -> Self {
            Self([CGPoint(x: -length, y: -width / 2), .zero, CGPoint(x: -length, y: width / 2)], isClosed: true, lineInset: length)
        }

        /// A diamond, as for a composition in a class diagram.
        public static func diamond(length: CGFloat = 12, width: CGFloat = 8) -> Self {
            let (middle, half) = (-length / 2, width / 2)
            return Self([CGPoint(x: -length, y: 0), CGPoint(x: middle, y: -half), .zero, CGPoint(x: middle, y: half)], isClosed: true, lineInset: length)
        }

        /// A circle that touches the end of the line.
        public static func circle(diameter: CGFloat = 7) -> Self {
            Self(path: Path(ellipseIn: CGRect(x: -diameter, y: -diameter / 2, width: diameter, height: diameter)), lineInset: diameter)
        }

        /// A stroke across the end of the line.
        public static func bar(width: CGFloat = 8) -> Self {
            Self([CGPoint(x: 0, y: -width / 2), CGPoint(x: 0, y: width / 2)], isClosed: false)
        }
    }
#endif
