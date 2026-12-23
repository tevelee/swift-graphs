#if canImport(SwiftUI)
    import SwiftUI

    /// The appearance of the vertices in a ``GraphDiagram``.
    ///
    /// A vertex style works like a `ButtonStyle`. The diagram provides the labels, and the style decides what goes around them:
    ///
    /// ```swift
    /// struct CardStyle: GraphVertexStyle {
    ///     func makeBody(configuration: Configuration) -> some View {
    ///         configuration.label
    ///             .padding()
    ///             .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    ///             .shadow(radius: configuration.incomingCount == 0 ? 8 : 2)
    ///     }
    /// }
    ///
    /// GraphDiagram(modules).graphVertexStyle(CardStyle())
    /// ```
    ///
    /// A style can read the environment with `@Environment`.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    @MainActor
    public protocol GraphVertexStyle: DynamicProperty {
        /// The view of a vertex.
        associatedtype Body: View

        /// The label and other properties of a vertex.
        typealias Configuration = GraphVertexStyleConfiguration

        /// Creates the view of a vertex.
        @ViewBuilder
        func makeBody(configuration: Configuration) -> Body

        /// The shape at which lines end. It is a rectangle by default.
        func outline(configuration: Configuration) -> GraphVertexOutline
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle {
        public func outline(configuration _: Configuration) -> GraphVertexOutline { .rectangle }
    }

    /// The properties of a vertex that a ``GraphVertexStyle`` draws.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphVertexStyleConfiguration {
        /// The label from the diagram.
        public struct Label: View {
            let content: AnyView
            public var body: some View { content }
        }

        /// The label from the diagram.
        public let label: Label

        /// The vertex. Use `vertex.base as? String` to get back a vertex of type `String`.
        public let vertex: AnyHashable

        /// The number of edges that lead to the vertex. It is zero for the starting points of a workflow.
        public let incomingCount: Int

        /// The number of edges that leave the vertex.
        public let outgoingCount: Int
    }

    /// The shape at which lines end when they reach a vertex.
    public enum GraphVertexOutline: Hashable, Sendable {
        /// The frame of the view.
        case rectangle
        /// A circle or an ellipse that fills the frame.
        case ellipse
    }

    // MARK: - Built-in styles

    /// Shows labels as they are.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct PlainGraphVertexStyle: GraphVertexStyle {
        public init() {}
        public func makeBody(configuration: Configuration) -> some View { configuration.label }
    }

    /// Puts a border around labels.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct BorderedGraphVertexStyle<Outline: InsettableShape>: GraphVertexStyle {
        let border: AnyShapeStyle
        let lineWidth: CGFloat
        let shape: Outline

        public func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(shape.strokeBorder(border, lineWidth: lineWidth))
        }
    }

    /// Puts a colored shape behind labels.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct FilledGraphVertexStyle<Outline: Shape>: GraphVertexStyle {
        let fill: AnyShapeStyle
        let shape: Outline

        public func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(shape.fill(fill))
        }
    }

    /// Puts labels in circles that are large enough for them.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct CircleGraphVertexStyle: GraphVertexStyle {
        let fill: AnyShapeStyle

        public func makeBody(configuration: Configuration) -> some View {
            Enclosure { configuration.label }.background(Circle().fill(fill))
        }

        public func outline(configuration _: Configuration) -> GraphVertexOutline { .ellipse }

        /// A square whose circle encloses the label.
        private struct Enclosure: Layout {
            func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
                let side = subviews.map { $0.sizeThatFits(.unspecified) }.map { hypot($0.width, $0.height) + 6 }.max() ?? 0
                return CGSize(width: side, height: side)
            }

            func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) {
                for subview in subviews { subview.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified) }
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle where Self == PlainGraphVertexStyle {
        /// Shows labels as they are.
        public static var plain: Self { .init() }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle where Self == BorderedGraphVertexStyle<RoundedRectangle> {
        /// Puts a thin gray border around labels. This is the default.
        public static var bordered: Self { .bordered(.secondary) }

        /// Puts a border with round corners around labels.
        public static func bordered(_ border: some ShapeStyle, lineWidth: CGFloat = 1) -> Self {
            .bordered(border, lineWidth: lineWidth, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle {
        /// Puts a border in the shape of your choice around labels.
        public static func bordered<Outline>(_ border: some ShapeStyle, lineWidth: CGFloat = 1, in shape: Outline) -> Self
        where Self == BorderedGraphVertexStyle<Outline> { .init(border: AnyShapeStyle(border), lineWidth: lineWidth, shape: shape) }

        /// Puts a colored shape behind labels.
        public static func filled<Outline>(_ fill: some ShapeStyle, in shape: Outline) -> Self
        where Self == FilledGraphVertexStyle<Outline> { .init(fill: AnyShapeStyle(fill), shape: shape) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle where Self == FilledGraphVertexStyle<RoundedRectangle> {
        /// Puts a gray background with round corners behind labels.
        public static var filled: Self { .filled(.quaternary) }

        /// Puts a background with round corners behind labels.
        public static func filled(_ fill: some ShapeStyle) -> Self { .filled(fill, in: RoundedRectangle(cornerRadius: 8)) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle where Self == CircleGraphVertexStyle {
        /// Puts labels in gray circles.
        public static var circle: Self { .circle(.quaternary) }

        /// Puts labels in circles that are large enough for them.
        public static func circle(_ fill: some ShapeStyle) -> Self { .init(fill: AnyShapeStyle(fill)) }
    }

    // MARK: - Outlines

    extension GraphVertexOutline {
        /// The distance from the middle to the top of the shape, at a horizontal offset from the center.
        func halfHeight(_ size: CGSize, at offset: CGFloat) -> CGFloat {
            guard self == .ellipse, size.width > 0 else { return size.height / 2 }
            let share = min(1, abs(offset) / (size.width / 2))
            return size.height / 2 * (1 - share * share).squareRoot()
        }

        /// The point where a line from inside the shape crosses its border.
        ///
        /// - Parameters:
        ///   - size: The size of the shape.
        ///   - offset: Where the line starts, measured from the center.
        ///   - target: Where the line goes.
        ///   - center: The center of the shape.
        /// - Returns: The point on the border.
        func border(_ size: CGSize, from offset: CGSize, toward target: CGPoint, center: CGPoint) -> CGPoint {
            let start = center + offset
            let length = start.distance(to: target)
            let (a, b) = (size.width / 2, size.height / 2)
            guard length > 0, a > 0, b > 0 else { return start }
            let (dx, dy) = ((target.x - start.x) / length, (target.y - start.y) / length)
            let distance: CGFloat
            switch self {
                case .rectangle:
                    func exit(_ half: CGFloat, _ offset: CGFloat, _ step: CGFloat) -> CGFloat {
                        step == 0 ? .infinity : (half - offset * (step > 0 ? 1 : -1)) / abs(step)
                    }
                    distance = min(exit(a, offset.width, dx), exit(b, offset.height, dy))
                case .ellipse:
                    // Solve ((x + t dx) / a)² + ((y + t dy) / b)² = 1 for t.
                    let (px, py, qx, qy) = (offset.width / a, offset.height / b, dx / a, dy / b)
                    let (square, half) = (qx * qx + qy * qy, px * qx + py * qy)
                    let root = half * half - square * (px * px + py * py - 1)
                    distance = root > 0 ? ((root.squareRoot() - half) / square) : 0
            }
            return CGPoint(x: start.x + dx * max(0, distance), y: start.y + dy * max(0, distance))
        }
    }
#endif
