#if canImport(SwiftUI)
    import SwiftUI

    /// A noninteractive drafting grid for a diagram's background.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct GraphGrid: View {
        /// How to mark regular intervals in the diagram.
        public enum Pattern: Sendable {
            /// A dot at each intersection.
            case dots
            /// A continuous grid.
            case lines
        }

        private let pattern: Pattern
        private let spacing: CGFloat
        private let color: Color

        /// Draws a subtle grid spaced in diagram points, with at least four points between marks.
        public init(_ pattern: Pattern = .dots, spacing: CGFloat = 16, color: Color = .secondary.opacity(0.28)) {
            self.pattern = pattern
            self.spacing = max(4, spacing)
            self.color = color
        }

        public var body: some View {
            Canvas { context, size in
                var path = Path()
                let columns = stride(from: spacing / 2, to: size.width, by: spacing)
                let rows = stride(from: spacing / 2, to: size.height, by: spacing)
                switch pattern {
                    case .dots:
                        for x in columns {
                            for y in rows { path.addEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)) }
                        }
                        context.fill(path, with: .color(color))
                    case .lines:
                        for x in columns {
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: size.height))
                        }
                        for y in rows {
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: size.width, y: y))
                        }
                        context.stroke(path, with: .color(color), lineWidth: 0.5)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
#endif
