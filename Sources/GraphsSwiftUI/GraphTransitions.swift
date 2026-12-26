#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Applies a transition when vertices appear or disappear in an animated update.
        /// Vertices with matching descriptors keep their identity.
        public func graphVertexTransition(_ transition: AnyTransition) -> Self {
            var result = self
            result.vertexTransition = transition
            return result
        }

        /// Applies a transition when edges appear or disappear in an animated update.
        /// Edge views match by hashable descriptor, or by ordered endpoints when
        /// the descriptor is not hashable. Repeated matches follow occurrence order.
        public func graphEdgeTransition(_ transition: AnyTransition) -> Self {
            var result = self
            result.edgeTransition = transition
            return result
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension AnyTransition {
        /// Reveals an edge from source to destination and retracts it on removal.
        /// Applies to graph diagram styles using `GraphDiagramEdgeConfiguration.stroke(_:style:showsArrowhead:)`.
        @MainActor public static var draw: Self {
            .modifier(active: DiagramEdgeDrawing(animatableData: 0), identity: DiagramEdgeDrawing(animatableData: 1))
        }
    }

    private enum DrawingProgressKey: EnvironmentKey {
        static let defaultValue: CGFloat = 1
    }

    extension EnvironmentValues {
        fileprivate var diagramEdgeProgress: CGFloat {
            get { self[DrawingProgressKey.self] }
            set { self[DrawingProgressKey.self] = newValue }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct DiagramEdgeDrawing: ViewModifier, Animatable {
        var animatableData: CGFloat

        func body(content: Content) -> some View {
            content.environment(\.diagramEdgeProgress, animatableData)
        }
    }

    struct DiagramEdgeDrawingReader<Content: View>: View {
        @Environment(\.diagramEdgeProgress) private var progress
        @ViewBuilder let content: (DiagramEdgeProgress) -> Content

        var body: some View { content(DiagramEdgeProgress(progress)) }
    }

    struct DiagramEdgeProgress {
        private let fraction: CGFloat

        init(_ value: CGFloat) { fraction = min(max(value, 0), 1) }

        func trim(_ path: Path) -> Path {
            if fraction == 1 { return path }
            if fraction == 0 { return Path() }
            return path.trimmedPath(from: 0, to: fraction)
        }

        // Reveal the label around the midpoint and fade in the arrow near the end.
        var labelOpacity: Double { min(max((fraction - 0.4) * 5, 0), 1) }
        var arrowOpacity: Double { min(max((fraction - 0.875) * 8, 0), 1) }
    }
#endif
