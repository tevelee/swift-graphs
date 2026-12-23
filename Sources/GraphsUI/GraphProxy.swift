#if canImport(SwiftUI)
    import SwiftUI

    /// Tells where the parts of a ``GraphDiagram`` are.
    ///
    /// You get a proxy from `graphBackground` and `graphOverlay`. All positions refer to the view with that modifier.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphProxy {
        /// The area of the whole diagram.
        public let frame: CGRect

        private let geometry: DiagramGeometry

        init(_ geometry: DiagramGeometry, frame: CGRect) {
            self.geometry = geometry
            self.frame = frame
        }

        /// The area of each layer, starting with the first. It is empty unless the arrangement has layers.
        public var layers: [CGRect] { geometry.layers.map(convert) }

        /// The area of a vertex, or nil if the vertex is not in the graph.
        public func frame(of vertex: some Hashable) -> CGRect? {
            geometry.number(AnyHashable(vertex)).map { index in
                let (center, size) = (geometry.centers[index], geometry.sizes[index])
                return convert(CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height))
            }
        }

        /// The smallest area that contains some vertices, or nil if none of them is in the graph.
        ///
        /// - Parameters:
        ///   - vertices: The vertices. Others can lie in the same area.
        ///   - padding: Extra space on each side.
        /// - Returns: The area, or nil if none of the vertices is in the graph.
        public func frame(around vertices: some Sequence<some Hashable>, padding: CGFloat = 0) -> CGRect? {
            let area = vertices.reduce(CGRect.null) { area, vertex in frame(of: vertex).map(area.union) ?? area }
            return area.isNull ? nil : area.insetBy(dx: -padding, dy: -padding)
        }

        /// The diagram can be moved and scaled inside the view that asks.
        private func convert(_ area: CGRect) -> CGRect {
            // SwiftUI rounds the frame to whole pixels, which is no change of scale.
            func scale(_ shown: CGFloat, _ original: CGFloat) -> CGFloat { original > 0 && abs(shown - original) > 1 ? shown / original : 1 }
            let (x, y) = (scale(frame.width, geometry.size.width), scale(frame.height, geometry.size.height))
            return CGRect(x: frame.minX + area.minX * x, y: frame.minY + area.minY * y, width: area.width * x, height: area.height * y)
        }
    }

    /// The positions in a diagram, measured from its top left corner.
    struct DiagramGeometry {
        let size: CGSize
        let centers: [CGPoint]
        let sizes: [CGSize]
        let layers: [CGRect]
        let number: (AnyHashable) -> Int?
    }

    /// Reports the positions in a diagram to the views around it.
    struct DiagramGeometryKey: PreferenceKey {
        struct Value {
            var geometry: DiagramGeometry?
            var frame: Anchor<CGRect>?
        }

        static var defaultValue: Value { .init() }

        // If a view contains several diagrams, the first one counts.
        static func reduce(value: inout Value, nextValue: () -> Value) {
            let next = nextValue()
            value.geometry = value.geometry ?? next.geometry
            value.frame = value.frame ?? next.frame
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension View {
        /// Adds views in front of a graph diagram, such as a selection or a note next to a vertex.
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
        /// If this view contains several diagrams, the proxy describes the first one.
        ///
        /// - Parameter content: The views to add. They cover this whole view.
        /// - Returns: A view with the additions in front.
        @MainActor
        public func graphOverlay(@ViewBuilder content: @escaping (GraphProxy) -> some View) -> some View {
            overlayPreferenceValue(DiagramGeometryKey.self) { DiagramDecoration(value: $0, content: content) }
        }

        /// Adds views behind a graph diagram, such as a stripe for each layer or a box around a group.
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
        /// If this view contains several diagrams, the proxy describes the first one.
        ///
        /// - Parameter content: The views to add. They cover this whole view.
        /// - Returns: A view with the additions behind.
        @MainActor
        public func graphBackground(@ViewBuilder content: @escaping (GraphProxy) -> some View) -> some View {
            backgroundPreferenceValue(DiagramGeometryKey.self) { DiagramDecoration(value: $0, content: content) }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct DiagramDecoration<Content: View>: View {
        let value: DiagramGeometryKey.Value
        let content: (GraphProxy) -> Content

        var body: some View {
            GeometryReader { reader in
                if let geometry = value.geometry, let frame = value.frame {
                    ZStack { content(GraphProxy(geometry, frame: reader[frame])) }.frame(width: reader.size.width, height: reader.size.height)
                }
            }
        }
    }
#endif
