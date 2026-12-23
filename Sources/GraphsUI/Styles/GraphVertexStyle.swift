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
    /// If the diagram has a ``GraphDiagram/vertexAction(_:)``, the style decides what triggers it:
    ///
    /// ```swift
    /// func makeBody(configuration: Configuration) -> some View {
    ///     Button { configuration.action?() } label: { configuration.label }
    ///         .buttonStyle(.borderedProminent)
    /// }
    /// ```
    ///
    /// Lines end at the frame of the view, or at the shape that you pass to `graphOutline`. A style can have its own `@State`, and read the
    /// environment with `@Environment`.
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

        /// What ``GraphDiagram/vertexAction(_:)`` does for this vertex, or nil if the diagram has no action.
        ///
        /// Call it from a `Button`, a gesture or anything else in your style.
        public let action: (() -> Void)?
    }

    // MARK: - Built-in styles

    /// Shows labels as they are.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct PlainGraphVertexStyle: GraphVertexStyle {
        public init() {}
        public func makeBody(configuration: Configuration) -> some View {
            configuration.label.triggers(configuration.action, in: Rectangle())
        }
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
                .triggers(configuration.action, in: shape)
                .graphOutline(shape)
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
                .triggers(configuration.action, in: shape)
                .graphOutline(shape)
        }
    }

    /// Puts labels in circles that are large enough for them.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct CircleGraphVertexStyle: GraphVertexStyle {
        let fill: AnyShapeStyle

        public func makeBody(configuration: Configuration) -> some View {
            Enclosure { configuration.label }
                .background(Circle().fill(fill))
                .triggers(configuration.action, in: Circle())
                .graphOutline(Circle())
        }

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
    extension View {
        /// Turns the view into a button if there is an action. The whole shape reacts, not only what is visible in it.
        @MainActor
        @ViewBuilder
        fileprivate func triggers(_ action: (() -> Void)?, in shape: some Shape) -> some View {
            if let action {
                Button(action: action) { contentShape(shape) }.buttonStyle(.plain)
            } else {
                self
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
#endif
