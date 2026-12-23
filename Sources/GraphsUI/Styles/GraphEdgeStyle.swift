#if canImport(SwiftUI)
    import SwiftUI

    /// The appearance of the edges in a ``GraphDiagram``.
    ///
    /// An edge style works like a `ButtonStyle`. The diagram provides the line and the label, and the style draws them:
    ///
    /// ```swift
    /// struct FlightStyle: GraphEdgeStyle {
    ///     func makeBody(configuration: Configuration) -> some View {
    ///         let line = configuration.line.routing(.arc())
    ///         line.stroke(.blue, style: StrokeStyle(lineWidth: 2, dash: [2, 6], dashPhase: 1))
    ///         Image(systemName: "airplane")
    ///             .rotationEffect(line.angle(at: 0.5))
    ///             .position(line.midpoint)
    ///     }
    /// }
    ///
    /// GraphDiagram(flights).graphEdgeStyle(FlightStyle())
    /// ```
    ///
    /// The view covers the whole diagram. Place other views with `position` and the points of the line. A style can have its own `@State`, and
    /// read the environment with `@Environment`.
    ///
    /// If the diagram has a ``GraphDiagram/edgeAction(_:)``, the style decides what triggers it, for example a button on the line:
    ///
    /// ```swift
    /// func makeBody(configuration: Configuration) -> some View {
    ///     configuration.line.stroke(.secondary)
    ///     Button("Remove", systemImage: "xmark.circle.fill") { configuration.action?() }
    ///         .labelStyle(.iconOnly)
    ///         .position(configuration.line.midpoint)
    /// }
    /// ```
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    @MainActor
    public protocol GraphEdgeStyle: DynamicProperty {
        /// The view of an edge.
        associatedtype Body: View

        /// The line, label and other properties of an edge.
        typealias Configuration = GraphEdgeStyleConfiguration

        /// Creates the view of an edge.
        @ViewBuilder
        func makeBody(configuration: Configuration) -> Body
    }

    /// The properties of an edge that a ``GraphEdgeStyle`` draws.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphEdgeStyleConfiguration {
        /// The label from the diagram.
        public struct Label: View {
            let content: AnyView
            public var body: some View { content }
        }

        /// The line from one vertex to the other.
        public let line: GraphLine

        /// The label from the diagram, or nil if edges have no labels.
        public let label: Label?

        /// The vertex the edge leaves. Use `source.base as? String` to get back a vertex of type `String`.
        public let source: AnyHashable

        /// The vertex the edge enters.
        public let destination: AnyHashable

        /// Whether the edge has a direction. It is false in an undirected graph.
        public let isDirected: Bool

        /// Whether the line runs against the usual direction of the layout. In layers, that is an edge that closes a cycle.
        public let isReversed: Bool

        /// Whether the edge leads back to the vertex it leaves.
        public let isLoop: Bool

        /// What ``GraphDiagram/edgeAction(_:)`` does for this edge, or nil if the diagram has no action.
        ///
        /// Call it from a `Button`, a gesture or anything else in your style.
        public let action: (() -> Void)?
    }

    // MARK: - Built-in style

    /// Draws a line with an arrowhead, and the label in the middle.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct LineGraphEdgeStyle: GraphEdgeStyle {
        let content: AnyShapeStyle
        let stroke: StrokeStyle
        let routing: any GraphLineRouting
        let arrowhead: GraphArrowhead?

        public func makeBody(configuration: Configuration) -> some View {
            let line = configuration.line.routing(routing).arrowhead(configuration.isDirected ? arrowhead : nil)
            if let action = configuration.action {
                Button(action: action) {
                    // A finger needs more space than a thin line has.
                    line.drawn(with: content, style: stroke).contentShape(LineArea(line: line, width: max(stroke.lineWidth, 20)))
                    if let label = configuration.label {
                        self.label(label, on: line)
                    } else {
                        Color.clear.frame(width: 1, height: 1).position(line.midpoint)
                            .accessibilityLabel(Text(verbatim: "\(configuration.source.base) → \(configuration.destination.base)"))
                    }
                }
                .buttonStyle(.plain)
            } else {
                line.drawn(with: content, style: stroke)
                configuration.label.map { label($0, on: line) }
            }
        }

        @MainActor
        private func label(_ label: Configuration.Label, on line: GraphLine) -> some View {
            label
                .font(.caption)
                .padding(2)
                .background(.background)
                .position(line.midpoint)
        }

        /// The surroundings of a line.
        private struct LineArea: Shape {
            var line: GraphLine
            let width: CGFloat

            var animatableData: GraphLine.Points {
                get { line.animatableData }
                set { line.animatableData = newValue }
            }

            func path(in rect: CGRect) -> Path { line.path(in: rect).strokedPath(StrokeStyle(lineWidth: width, lineCap: .round)) }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphEdgeStyle where Self == LineGraphEdgeStyle {
        /// Draws thin gray curves with arrowheads. This is the default.
        public static var line: Self { .line(.secondary) }

        /// Draws lines with your own color, width, route and arrowhead.
        ///
        /// ```swift
        /// GraphDiagram(modules)
        ///     .graphEdgeStyle(.line(.blue, stroke: StrokeStyle(lineWidth: 2, dash: [6, 4]), routing: .stepped(), arrowhead: .triangle()))
        /// ```
        ///
        /// Labels interrupt the line. If the diagram is on a color, pass the same color to `backgroundStyle(_:)`.
        ///
        /// - Parameters:
        ///   - content: The color or gradient.
        ///   - stroke: The width, dashes and ends of the line.
        ///   - routing: The way the line takes between the vertices.
        ///   - arrowhead: The mark at the destination, or nil for none. Edges of an undirected graph have none.
        /// - Returns: A style that draws lines.
        public static func line(
            _ content: some ShapeStyle,
            stroke: StrokeStyle = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round),
            routing: some GraphLineRouting = CurvedGraphLineRouting(),
            arrowhead: GraphArrowhead? = .open()
        ) -> Self {
            .init(content: AnyShapeStyle(content), stroke: stroke, routing: routing, arrowhead: arrowhead)
        }
    }
#endif
