#if canImport(SwiftUI)
    import SwiftUI

    /// The styles in the environment. Nil stands for the default style.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct GraphStyles {
        var vertex: (any GraphVertexStyle)?
        var edge: (any GraphEdgeStyle)?
        /// The last one applies first, and can show the diagram in the one before.
        var diagrams: ArraySlice<any GraphDiagramStyle> = []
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

        /// Sets the structure and appearance of the graph diagrams of this view.
        ///
        /// ```swift
        /// GraphDiagram(modules).graphDiagramStyle(.layered(toward: .trailing))
        /// ```
        ///
        /// The style closest to the diagram applies. It can show the diagram in the next style around it with
        /// ``GraphDiagramStyleConfiguration/content``.
        ///
        /// The styles that `makeBody` sets for vertices and edges win over those outside. A style that you choose for a single vertex or edge
        /// wins over both.
        @MainActor
        public func graphDiagramStyle(_ style: some GraphDiagramStyle) -> some View {
            transformEnvironment(\.graphStyles.diagrams) { $0.append(style) }
        }
    }

    // MARK: - Applying styles

    // A style is a dynamic property. SwiftUI fills in its `@Environment` and `@State` values only when it is a property of a view.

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
