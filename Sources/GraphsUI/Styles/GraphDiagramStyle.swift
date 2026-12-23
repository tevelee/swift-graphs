#if canImport(SwiftUI)
    import SwiftUI

    /// The appearance of a whole ``GraphDiagram``.
    ///
    /// A diagram style gives a complete look a name. It combines the styles of vertices and edges with anything around the diagram:
    ///
    /// ```swift
    /// struct BlueprintStyle: GraphDiagramStyle {
    ///     func makeBody(configuration: Configuration) -> some View {
    ///         configuration.content
    ///             .graphVertexStyle(.bordered(.white, in: Rectangle()))
    ///             .graphEdgeStyle(.line(.white, routing: .stepped(cornerRadius: 0)))
    ///             .foregroundStyle(.white)
    ///             .padding()
    ///             .background(.blue)
    ///     }
    /// }
    ///
    /// GraphDiagram(modules).graphDiagramStyle(BlueprintStyle())
    /// ```
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    @MainActor
    public protocol GraphDiagramStyle: DynamicProperty {
        /// The view of a diagram.
        associatedtype Body: View

        /// The content of a diagram.
        typealias Configuration = GraphDiagramStyleConfiguration

        /// Creates the view of a diagram.
        @ViewBuilder
        func makeBody(configuration: Configuration) -> Body
    }

    /// The properties of a diagram that a ``GraphDiagramStyle`` draws.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphDiagramStyleConfiguration {
        /// The vertices and edges in their places.
        public struct Content: View {
            let content: AnyView
            public var body: some View { content }
        }

        /// The vertices and edges in their places.
        public let content: Content

        /// The number of vertices. Use it to show a placeholder for an empty graph.
        public let vertexCount: Int
    }

    // MARK: - Environment

    /// The styles in the environment. Nil stands for the default style.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct GraphStyles {
        var vertex: (any GraphVertexStyle)?
        var edge: (any GraphEdgeStyle)?
        var diagram: (any GraphDiagramStyle)?
        var showsEdgesInFront = false
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct GraphStylesKey: EnvironmentKey {
        static var defaultValue: GraphStyles { .init() }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension EnvironmentValues {
        var graphStyles: GraphStyles {
            get { self[GraphStylesKey.self] }
            set { self[GraphStylesKey.self] = newValue }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension View {
        /// Sets the appearance of the vertices in the graph diagrams of this view.
        ///
        /// ```swift
        /// GraphDiagram(modules).graphVertexStyle(.filled(.blue.opacity(0.2), in: Capsule()))
        /// ```
        @MainActor
        public func graphVertexStyle(_ style: some GraphVertexStyle) -> some View { environment(\.graphStyles.vertex, style) }

        /// Sets the appearance of the edges in the graph diagrams of this view.
        ///
        /// ```swift
        /// GraphDiagram(modules).graphEdgeStyle(.line(.blue, routing: .stepped()))
        /// ```
        @MainActor
        public func graphEdgeStyle(_ style: some GraphEdgeStyle) -> some View { environment(\.graphStyles.edge, style) }

        /// Sets the appearance of the graph diagrams of this view.
        ///
        /// The styles that `makeBody` sets for vertices and edges win over those outside. A style that you choose for a single vertex or edge
        /// wins over both.
        @MainActor
        public func graphDiagramStyle(_ style: some GraphDiagramStyle) -> some View { environment(\.graphStyles.diagram, style) }

        /// Draws edges in front of the vertices rather than behind them.
        @MainActor
        public func graphEdgesInFront(_ isInFront: Bool = true) -> some View { environment(\.graphStyles.showsEdgesInFront, isInFront) }
    }

    // MARK: - Applying styles

    // A style is a dynamic property. SwiftUI fills in its `@Environment` values only when it is a property of a view.

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct StyledVertex<Style: GraphVertexStyle>: View {
        let style: Style
        let configuration: GraphVertexStyleConfiguration
        var body: some View { style.makeBody(configuration: configuration) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct StyledEdge<Style: GraphEdgeStyle>: View {
        let style: Style
        let configuration: GraphEdgeStyleConfiguration
        var body: some View { style.makeBody(configuration: configuration) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct StyledDiagram<Style: GraphDiagramStyle>: View {
        let style: Style
        let configuration: GraphDiagramStyleConfiguration
        var body: some View { style.makeBody(configuration: configuration) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle {
        func apply(to configuration: Configuration) -> AnyView { AnyView(StyledVertex(style: self, configuration: configuration)) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphEdgeStyle {
        func apply(to configuration: Configuration) -> AnyView { AnyView(StyledEdge(style: self, configuration: configuration)) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle {
        func apply(to configuration: Configuration) -> AnyView { AnyView(StyledDiagram(style: self, configuration: configuration)) }
    }
#endif
