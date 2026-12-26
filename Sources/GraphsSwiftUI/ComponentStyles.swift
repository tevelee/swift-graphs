#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    private enum VertexStyleKey: EnvironmentKey {
        static var defaultValue: (any GraphVertexStyle)? { nil }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    private enum EdgeStyleKey: EnvironmentKey {
        static var defaultValue: (any GraphEdgeStyle)? { nil }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension EnvironmentValues {
        var graphVertexStyle: (any GraphVertexStyle)? {
            get { self[VertexStyleKey.self] }
            set { self[VertexStyleKey.self] = newValue }
        }

        var graphEdgeStyle: (any GraphEdgeStyle)? {
            get { self[EdgeStyleKey.self] }
            set { self[EdgeStyleKey.self] = newValue }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension View {
        /// Overrides just the vertex treatment of the inherited diagram style.
        public func graphVertexStyle(_ style: some GraphVertexStyle) -> some View {
            environment(\.graphVertexStyle, style)
        }

        /// Overrides just the connection treatment of the inherited diagram style.
        public func graphEdgeStyle(_ style: some GraphEdgeStyle) -> some View {
            environment(\.graphEdgeStyle, style)
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle where Self == CompactGraphDiagramStyle {
        /// The compact style's tinted capsule.
        public static var capsule: Self { .init() }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphVertexStyle where Self == NetworkGraphDiagramStyle {
        /// A circular label sized to fit its contents.
        public static var circle: Self { .init() }
    }

    /// Dashed strokes for provisional paths or optional dependencies.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct DashedGraphEdgeStyle: GraphEdgeStyle {
        /// Creates a dashed line style.
        public init() {}

        public func makeEdge(configuration: EdgeConfiguration) -> some View {
            let selected = configuration.isSelected || configuration.isIncidentToSelection
            let color = configuration.tint.map { AnyShapeStyle($0) } ?? (selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            configuration.stroke(color, style: StrokeStyle(lineWidth: selected ? 2 : 1.5, lineCap: .round, dash: [4, 5]))
        }
    }

    /// The default edge appearance with smooth turns between layers.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct CurvedGraphEdgeStyle: GraphEdgeStyle {
        /// Creates a curved line style.
        public init() {}

        public var edgeRouting: GraphEdgeRouting { .curved }

        public func makeEdge(configuration: EdgeConfiguration) -> some View {
            AutomaticGraphDiagramStyle().makeEdge(configuration: configuration)
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphEdgeStyle where Self == DashedGraphEdgeStyle {
        /// Draws a dashed connection.
        public static var dashed: Self { .init() }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphEdgeStyle where Self == CurvedGraphEdgeStyle {
        /// Bends each connection toward the destination.
        public static var curvedArrow: Self { .init() }
    }
#endif
