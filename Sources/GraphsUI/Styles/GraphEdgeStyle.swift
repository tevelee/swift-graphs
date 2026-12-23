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
    /// The view covers the whole diagram. Place other views with `position` and the points of the line. A style can read the environment
    /// with `@Environment`.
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

        /// Whether the line runs against the direction of a layered diagram, because the edge closes a cycle.
        public let isReversed: Bool

        /// Whether the edge leads back to the vertex it leaves.
        public let isLoop: Bool
    }

    // MARK: - Built-in style

    /// Draws a line with an arrowhead, and the label in the middle.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct LineGraphEdgeStyle: GraphEdgeStyle {
        let content: AnyShapeStyle
        let stroke: StrokeStyle
        let routing: GraphLineRouting
        let arrowhead: GraphArrowhead?

        public func makeBody(configuration: Configuration) -> some View {
            let line = configuration.line.routing(routing)
            line.arrowhead(configuration.isDirected ? arrowhead : nil).drawn(with: content, style: stroke)
            configuration.label?
                .font(.caption)
                .padding(2)
                .background(.background)
                .position(line.midpoint)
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
        ///   - routing: How the line gets from one label to the other.
        ///   - arrowhead: The mark at the destination, or nil for none. Edges of an undirected graph have none.
        /// - Returns: A style that draws lines.
        public static func line(
            _ content: some ShapeStyle,
            stroke: StrokeStyle = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round),
            routing: GraphLineRouting = .curved,
            arrowhead: GraphArrowhead? = .open()
        ) -> Self {
            .init(content: AnyShapeStyle(content), stroke: stroke, routing: routing, arrowhead: arrowhead)
        }
    }
#endif
