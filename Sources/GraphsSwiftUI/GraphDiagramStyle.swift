#if canImport(SwiftUI)
    import SwiftUI

    /// How to join two vertices. Loops, long layered edges, and parallel connections
    /// retain separate curved paths in every mode.
    public enum GraphEdgeRouting: Sendable {
        /// Draw a straight line between vertex outlines.
        case direct
        /// Bend smoothly into and out of each layer.
        case curved
        /// Turn at right angles halfway between layers.
        case orthogonal
    }

    private enum RoutingKey: EnvironmentKey {
        static let defaultValue: GraphEdgeRouting? = nil
    }

    /// The label and selection state of a single vertex.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct GraphDiagramVertexConfiguration {
        /// The view supplied by the diagram's vertex builder.
        public let label: AnyView
        /// Whether this vertex matches the selection binding.
        public let isSelected: Bool
        /// How many edge ends touch this vertex. A loop contributes two.
        public let degree: Int
        /// A color supplied by `vertexTint(_:)`, or nil to inherit the diagram tint.
        public let tint: Color?
    }

    /// One connection, expressed in the diagram's local coordinates.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct GraphDiagramEdgeConfiguration {
        /// The view supplied by the diagram's edge builder.
        public let label: AnyView
        /// Whether the edge builder supplies a label type other than `EmptyView`.
        public let hasLabel: Bool
        /// The measured frame of the source vertex.
        public let source: CGRect
        /// The measured frame of the destination vertex.
        public let destination: CGRect
        /// The connection between vertex boundaries, including any curvature.
        public let path: Path
        /// The connection ending at the base of the arrowhead. For undirected
        /// edges this is the full path.
        public let shaft: Path
        /// A filled arrow shape for a directed edge, or nil for an undirected edge.
        public let arrowhead: Path?
        /// The label position on the shaft, excluding the arrowhead.
        public let midpoint: CGPoint
        /// The center of the full route, including the space under the arrow.
        public let pathMidpoint: CGPoint
        let placedLabel: EdgeLabelPlacement?
        /// Center of the edge label after applying the diagram’s placement preferences.
        public var labelPosition: CGPoint { placedLabel?.center ?? midpoint }
        /// Rotation that keeps an edge-following label upright.
        public var labelAngle: Angle { placedLabel?.angle ?? .zero }
        /// Whether this edge is selected independently of its vertices.
        public let isSelected: Bool
        /// Whether either endpoint matches the selection binding.
        public let isIncidentToSelection: Bool
        /// A color supplied by `edgeTint(_:)`, or nil for the style's usual color.
        public let tint: Color?
        /// The routing preference of the enclosing diagram.
        public let routing: GraphEdgeRouting
        /// Whether the edge returns to its source.
        public let isLoop: Bool
        /// Whether the graph exposes a directed connection.
        public var isDirected: Bool { arrowhead != nil }
        /// The zero-based position among connections of this pair in either direction.
        public let parallelIndex: Int
        /// The number of connections of this pair, including reciprocal edges.
        public let parallelCount: Int
    }

    /// The appearance and outline of one vertex in a diagram.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    @MainActor
    public protocol GraphVertexStyle: DynamicProperty {
        /// The label and vertex state.
        typealias VertexConfiguration = GraphDiagramVertexConfiguration
        /// A convex outline centered on the label.
        associatedtype VertexShape: Shape = Rectangle
        /// The outline used for routing. The default is the vertex frame.
        var vertexShape: VertexShape { get }
        /// The view displayed for one vertex.
        associatedtype VertexBody: View
        /// Builds the vertex around its label.
        @ViewBuilder func makeVertex(configuration: VertexConfiguration) -> VertexBody
    }

    /// The appearance, label and preferred routing of one edge.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    @MainActor
    public protocol GraphEdgeStyle: DynamicProperty {
        /// The route, label and edge state.
        typealias EdgeConfiguration = GraphDiagramEdgeConfiguration
        /// The preferred route for single edges. A layout or view can override it.
        var edgeRouting: GraphEdgeRouting { get }
        /// The view displayed for one edge.
        associatedtype EdgeBody: View
        /// Draws an edge and positions its label.
        @ViewBuilder func makeEdge(configuration: EdgeConfiguration) -> EdgeBody
    }

    /// A reusable appearance for diagrams in a view hierarchy.
    ///
    /// Implement either method to replace just that part of the automatic style.
    /// The vertex body is measured at its ideal size. Each edge body receives
    /// the entire diagram as its proposed size, behind the vertices.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    @MainActor
    public protocol GraphDiagramStyle: GraphVertexStyle, GraphEdgeStyle {}

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle where VertexShape == Rectangle {
        /// Uses the entire frame as the outline.
        public var vertexShape: Rectangle { Rectangle() }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphEdgeStyle {
        /// Connects vertices directly.
        public var edgeRouting: GraphEdgeRouting { .direct }

    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle {
        /// Uses the default rounded vertex treatment.
        public func makeVertex(configuration: VertexConfiguration) -> some View {
            let color = configuration.resolvedTint
            let shape = AutomaticGraphDiagramStyle().vertexShape
            return configuration.label
                .font(.body.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(color.opacity(configuration.isSelected ? 0.16 : 0.04), in: shape)
                .background(.background, in: shape)
                .overlay {
                    shape.strokeBorder(color.opacity(configuration.isSelected ? 1 : 0.45), lineWidth: configuration.isSelected ? 2 : 1)
                }
        }

        /// Draws the proposed route and centers the label on it.
        public func makeEdge(configuration: EdgeConfiguration) -> some View {
            let secondary = configuration.routing == .orthogonal ? AnyShapeStyle(Color.gray) : AnyShapeStyle(.secondary)
            let fallback = configuration.isSelected || configuration.isIncidentToSelection ? AnyShapeStyle(.tint) : secondary
            let color = configuration.tint.map { AnyShapeStyle($0) } ?? fallback
            let width: CGFloat = configuration.isSelected || configuration.isIncidentToSelection || configuration.tint != nil ? 2 : 1.5
            return configuration.stroke(color, style: StrokeStyle(lineWidth: width))
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramEdgeConfiguration {
        /// Draws the route with a custom stroke while keeping the label legible.
        /// Undirected edges never display an arrowhead.
        @MainActor
        @ViewBuilder
        public func stroke(
            _ content: some ShapeStyle,
            style: StrokeStyle = StrokeStyle(lineWidth: 1.5),
            showsArrowhead: Bool = true
        ) -> some View {
            DiagramEdgeDrawingReader { progress in
                let line = ZStack(alignment: .topLeading) {
                    progress.trim(showsArrowhead ? shaft : path).stroke(content, style: style)
                    if showsArrowhead { arrowhead?.fill(content).opacity(progress.arrowOpacity) }
                }
                if hasLabel {
                    ZStack(alignment: .topLeading) {
                        line
                        label
                            .font(.caption)
                            .fixedSize()
                            // Cut the stroke out behind the label, even on a gradient.
                            .background { Rectangle().fill(Color.black).padding(-2).blendMode(.destinationOut) }
                            .rotationEffect(labelAngle)
                            .position(placedLabel?.center ?? (showsArrowhead ? midpoint : pathMidpoint))
                            .opacity(progress.labelOpacity)
                    }
                    .compositingGroup()
                } else {
                    line
                }
            }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == AutomaticGraphDiagramStyle {
        /// The default diagram appearance.
        public static var automatic: AutomaticGraphDiagramStyle {
            AutomaticGraphDiagramStyle()
        }
    }

    /// A diagram with rounded vertices and arrows for directed edges.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct AutomaticGraphDiagramStyle: GraphDiagramStyle {
        /// Creates the default style.
        public nonisolated init() {}

        /// Follow the rounded border when an edge arrives near a corner.
        public var vertexShape: RoundedRectangle { RoundedRectangle(cornerRadius: 10, style: .continuous) }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    private enum DiagramStyleKey: EnvironmentKey {
        static var defaultValue: any GraphDiagramStyle { AutomaticGraphDiagramStyle() }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension EnvironmentValues {
        var graphEdgeRouting: GraphEdgeRouting? {
            get { self[RoutingKey.self] }
            set { self[RoutingKey.self] = newValue }
        }

        var graphDiagramStyle: any GraphDiagramStyle {
            get { self[DiagramStyleKey.self] }
            set { self[DiagramStyleKey.self] = newValue }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension View {
        /// Overrides the routing preferred by the current style for diagrams in this view.
        public func graphEdgeRouting(_ routing: GraphEdgeRouting) -> some View {
            environment(\.graphEdgeRouting, routing)
        }

        /// Sets the appearance for every graph diagram in this view.
        public func graphDiagramStyle(_ style: some GraphDiagramStyle) -> some View {
            environment(\.graphDiagramStyle, style)
        }
    }
#endif
