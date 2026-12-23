#if canImport(SwiftUI)
    import SwiftUI

    // Vertices report where they are, wherever a style puts them. Edges and the views around a diagram look them up.

    /// What the vertices and layouts of a view report.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct GraphGeometry {
        struct Vertex {
            let frame: Anchor<CGRect>
            var outline: Outline?
            /// Whether another view stands in for the vertex. If the vertex itself is on the screen, too, that one counts.
            var isSubstitute = false
        }

        struct Outline {
            let frame: Anchor<CGRect>
            let path: (CGRect) -> Path
        }

        struct Arrangement {
            let frame: Anchor<CGRect>
            let plan: GraphPlan
        }

        var vertices: [AnyHashable: Vertex] = [:]
        /// The outline that a label or vertex style chooses, on its way to the vertex.
        var outline: Outline?
        var arrangements: [Arrangement] = []

        mutating func merge(_ other: Self) {
            // If a vertex appears twice, the first one counts.
            vertices.merge(other.vertices) { first, second in first.isSubstitute ? second : first }
            outline = outline ?? other.outline
            arrangements += other.arrangements
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct GraphGeometryKey: PreferenceKey {
        static var defaultValue: GraphGeometry { .init() }

        static func reduce(value: inout GraphGeometry, nextValue: () -> GraphGeometry) { value.merge(nextValue()) }
    }

    private struct VertexEnvironmentKey: EnvironmentKey {
        static var defaultValue: Bool { false }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct SceneEnvironmentKey: EnvironmentKey {
        static var defaultValue: GraphScene? { nil }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension EnvironmentValues {
        /// Whether a view is a part of a vertex, rather than of the diagram around the vertices.
        var isInGraphVertex: Bool {
            get { self[VertexEnvironmentKey.self] }
            set { self[VertexEnvironmentKey.self] = newValue }
        }

        /// The positions of all vertices, for the edges in a background or overlay.
        var graphScene: GraphScene? {
            get { self[SceneEnvironmentKey.self] }
            set { self[SceneEnvironmentKey.self] = newValue }
        }
    }

    // MARK: - Vertices and edges

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyleConfiguration.Vertex: View {
        public var body: some View { VertexView(vertex: self) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct VertexView: View {
        let vertex: GraphDiagramStyleConfiguration.Vertex

        @Environment(\.graphStyles.vertex) private var style

        var body: some View {
            let style = vertex.style ?? style ?? BorderedGraphVertexStyle<RoundedRectangle>.bordered
            // Several views in one label stay together.
            ZStack {
                style.apply(
                    to: .init(
                        label: vertex.label,
                        vertex: vertex.id,
                        incomingCount: vertex.incomingCount,
                        outgoingCount: vertex.outgoingCount,
                        action: vertex.action
                    )
                )
            }
            .environment(\.isInGraphVertex, true)
            // A label can contain a diagram of its own. What that one reports stays inside.
            .transformAnchorPreference(key: GraphGeometryKey.self, value: .bounds) { geometry, frame in
                geometry = GraphGeometry(vertices: [vertex.id: .init(frame: frame, outline: geometry.outline)])
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyleConfiguration.Edge: View {
        public var body: some View { EdgeView(edge: self) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct EdgeView: View {
        let edge: GraphDiagramStyleConfiguration.Edge

        @Environment(\.graphStyles.edge) private var style
        @Environment(\.graphScene) private var scene

        var body: some View {
            let style = edge.style ?? style ?? LineGraphEdgeStyle.line
            ZStack {
                if let scene, let line = scene.line(of: edge) {
                    style.apply(
                        to: .init(
                            line: line,
                            label: edge.label,
                            source: edge.source,
                            destination: edge.destination,
                            isDirected: edge.isDirected,
                            isReversed: scene.route(of: edge.id)?.isReversed ?? false,
                            isLoop: edge.isLoop,
                            action: edge.action
                        )
                    )
                }
            }
        }
    }

    // MARK: - Outlines

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension View {
        /// Lets the lines of a graph diagram end at a shape in this view, rather than at the frame of the whole vertex.
        ///
        /// Use it in a ``GraphVertexStyle`` or in the label of a vertex, on the view that lines should reach. Here, they reach the circle and not
        /// the text next to it:
        ///
        /// ```swift
        /// struct StationStyle: GraphVertexStyle {
        ///     func makeBody(configuration: Configuration) -> some View {
        ///         HStack {
        ///             Circle().frame(width: 12, height: 12)
        ///                 .graphOutline(Circle())
        ///             configuration.label
        ///         }
        ///     }
        /// }
        /// ```
        ///
        /// In a ``GraphDiagramStyle``, it works the other way around: put it on a view that contains a vertex, and lines stop at that larger view.
        ///
        /// ```swift
        /// configuration.vertices.arranged(by: .layered) { vertex in
        ///     VStack {
        ///         vertex
        ///         Text("Used by \(vertex.incomingCount)").font(.caption)
        ///     }
        ///     .graphOutline(Rectangle())
        /// }
        /// ```
        ///
        /// Lines aim at the middle of the frame, and stop where they reach the shape. If they do not reach it, they stop at the frame.
        ///
        /// - Parameter shape: The shape. It fills the frame of this view.
        /// - Returns: A view that lines can reach.
        @MainActor
        public func graphOutline(_ shape: some Shape) -> some View { modifier(OutlineModifier(shape: shape)) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct OutlineModifier<Outline: Shape>: ViewModifier {
        let shape: Outline

        @Environment(\.isInGraphVertex) private var isInVertex

        func body(content: Content) -> some View {
            content.transformAnchorPreference(key: GraphGeometryKey.self, value: .bounds) { geometry, frame in
                let outline = GraphGeometry.Outline(frame: frame) { shape.path(in: $0) }
                if isInVertex {
                    geometry.outline = outline
                } else {
                    for id in geometry.vertices.keys { geometry.vertices[id]?.outline = outline }
                }
            }
        }
    }
#endif
