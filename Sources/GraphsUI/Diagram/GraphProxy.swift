#if canImport(SwiftUI)
    import SwiftUI

    /// Tells where the parts of a ``GraphDiagram`` are.
    ///
    /// You get a proxy from `graphBackground` and `graphOverlay`. All positions refer
    /// to the view with that modifier.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphProxy {
        let scene: GraphScene

        /// The area of the whole diagram. It is empty if there are no vertices.
        public var frame: CGRect { scene.frame }

        /// The areas that a ``GraphLayout`` marks, such as the layers of a ``LayeredGraphLayout``, starting with the first.
        public var areas: [CGRect] { scene.areas }

        /// The area of a vertex, or nil if the vertex is not on the screen.
        public func frame(of vertex: some Hashable) -> CGRect? { scene.vertices[AnyHashable(vertex)]?.frame }

        /// The smallest area that contains some vertices, or nil if none of them is on the screen.
        ///
        /// - Parameters:
        ///   - vertices: The vertices. Others can lie in the same area.
        ///   - padding: Extra space on each side.
        /// - Returns: The area, or nil if there is none.
        public func frame(around vertices: some Sequence<some Hashable>, padding: CGFloat = 0) -> CGRect? {
            let area = vertices.reduce(CGRect.null) { area, vertex in frame(of: vertex).map(area.union) ?? area }
            return area.isNull ? nil : area.insetBy(dx: -padding, dy: -padding)
        }

        /// The line of an edge, or nil if one of its vertices is not on the screen.
        ///
        /// Edges draw themselves in the current ``GraphEdgeStyle``. Use this method to draw something else along an edge.
        public func line(of edge: GraphDiagramStyleConfiguration.Edge) -> GraphLine? { scene.line(of: edge) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension View {
        /// Adds views in front of the vertices in this view, such as a selection or a note.
        ///
        /// ```swift
        /// GraphDiagram(modules).graphOverlay { proxy in
        ///     if let selection, let frame = proxy.frame(of: selection) {
        ///         RoundedRectangle(cornerRadius: 10).stroke(.orange, lineWidth: 3)
        ///             .frame(width: frame.width + 6, height: frame.height + 6)
        ///             .position(x: frame.midX, y: frame.midY)
        ///     }
        /// }
        /// ```
        ///
        /// In a ``GraphDiagramStyle``, it can also draw the edges in front of the vertices.
        ///
        /// Positions count from the left in every language. That is why the views you add are laid out from left to right.
        ///
        /// - Parameter content: The views to add. They cover this whole view.
        /// - Returns: A view with the additions in front.
        @MainActor
        public func graphOverlay(@ViewBuilder content: @escaping (GraphProxy) -> some View) -> some View {
            overlayPreferenceValue(GraphGeometryKey.self) { Decoration(geometry: $0, content: content) }
        }

        /// Adds views behind the vertices in this view, such as a stripe for each layer or a box around a group.
        ///
        /// ```swift
        /// GraphDiagram(modules).graphBackground { proxy in
        ///     if let group = proxy.frame(around: ["Feed", "Player"], padding: 12) {
        ///         RoundedRectangle(cornerRadius: 16).fill(.yellow.opacity(0.2))
        ///             .frame(width: group.width, height: group.height)
        ///             .position(x: group.midX, y: group.midY)
        ///     }
        /// }
        /// ```
        ///
        /// In a ``GraphDiagramStyle``, it draws the edges:
        ///
        /// ```swift
        /// VStack { configuration.vertices }
        ///     .graphBackground { _ in configuration.edges }
        /// ```
        ///
        /// Positions count from the left in every language. That is why the views you add are laid out from left to right.
        ///
        /// - Parameter content: The views to add. They cover this whole view.
        /// - Returns: A view with the additions behind.
        @MainActor
        public func graphBackground(@ViewBuilder content: @escaping (GraphProxy) -> some View) -> some View {
            backgroundPreferenceValue(GraphGeometryKey.self) { Decoration(geometry: $0, content: content) }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct Decoration<Content: View>: View {
        let geometry: GraphGeometry
        let content: (GraphProxy) -> Content

        var body: some View {
            GeometryReader { reader in
                let scene = GraphScene(geometry, in: reader)
                ZStack { content(GraphProxy(scene: scene)) }
                    .frame(width: reader.size.width, height: reader.size.height)
                    .environment(\.graphScene, scene)
                    // SwiftUI mirrors positions and shapes in some languages, but not the frames that it reports.
                    .environment(\.layoutDirection, .leftToRight)
            }
            // The label of an edge can contain a diagram of its own.
            .transformPreference(GraphGeometryKey.self) { $0 = .init() }
        }
    }
#endif
