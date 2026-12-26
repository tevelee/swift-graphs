#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// A snapshot of a diagram in local points, before any viewport scaling.
    /// The origin is the top leading corner, as for SwiftUI's `position(_:)`.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct GraphDiagramProxy<Vertex: Hashable, Edge> {
        /// Vertex descriptors in graph order.
        public let vertices: [Vertex]
        /// Edge occurrences in graph order.
        public let edges: [Edge]
        /// The unscaled diagram rectangle.
        public let bounds: CGRect
        let frames: [Vertex: CGRect]
        let paths: [Path?]
        weak var camera: DiagramCamera?

        /// The measured rectangle of a vertex, including its style and drag offset.
        public func frame(of vertex: Vertex) -> CGRect? { frames[vertex] }

        /// The enclosing rectangle of all listed vertices present in this diagram.
        public func frame<S: Sequence>(of vertices: S) -> CGRect? where S.Element == Vertex {
            let frame = vertices.reduce(CGRect.null) { $0.union(frames[$1] ?? .null) }
            return frame.isNull ? nil : frame
        }

        // DragGesture locations are measured from the left. SwiftUI mirrors
        // positions and paths, so the proxy uses the leading edge instead.
        func leading(_ point: CGPoint, direction: LayoutDirection) -> CGPoint {
            direction == .rightToLeft ? CGPoint(x: bounds.width - point.x, y: point.y) : point
        }

        /// The last drawn vertex whose frame contains this point.
        public func vertex(at point: CGPoint) -> Vertex? {
            vertices.last { frames[$0]?.contains(point) == true }
        }

        /// The first path with this descriptor. Use `path(at:)` to distinguish equal occurrences.
        public func path(of edge: Edge) -> Path? where Edge: Equatable {
            edges.firstIndex(of: edge).flatMap { path(at: $0) }
        }

        /// The full path of a particular edge occurrence, including the arrow tip.
        public func path(at index: Int) -> Path? {
            paths.indices.contains(index) ? paths[index] : nil
        }

        /// Centers a vertex in the reader, optionally changing magnification.
        @MainActor public func focus(on vertex: Vertex, scale: CGFloat? = nil) {
            guard let frame = frames[vertex] else { return }
            camera?.center(CGPoint(x: frame.midX, y: frame.midY), in: bounds, scale: scale)
        }

        /// Centers a diagram point at the current scale.
        @MainActor public func center(on point: CGPoint) { camera?.center(point, in: bounds, scale: nil) }

        /// Magnifies the diagram around the current center of the viewport.
        /// Values above one zoom in. Values between zero and one zoom out.
        @MainActor public func zoom(by factor: CGFloat) { camera?.zoom(by: factor) }

        /// Centers the original layout at its natural size, subject to the zoom limits.
        @MainActor public func resetViewport() { camera?.reset() }

        /// Fits all vertices and the diagram bounds in the reader, subject to the zoom limits.
        @MainActor public func zoomToFit(padding: CGFloat = 12) {
            guard let camera, padding.isFinite, padding >= 0, camera.size.width > 2 * padding, camera.size.height > 2 * padding else { return }
            let rect = frames.values.reduce(bounds) { $0.union($1) }
            guard rect.width > 0, rect.height > 0 else { return }
            let scale = min((camera.size.width - 2 * padding) / rect.width, (camera.size.height - 2 * padding) / rect.height)
            camera.center(CGPoint(x: rect.midX, y: rect.midY), in: bounds, scale: scale)
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Geometry supplied to annotations and decorations.
        public typealias Proxy = GraphDiagramProxy<Vertex, Edge>

        /// Adds a view above vertices, in the diagram's local coordinates.
        public func graphOverlay<Content: View>(@ViewBuilder _ content: @escaping (Proxy) -> Content) -> Self {
            var result = self
            result.overlays.append { AnyView(content($0)) }
            return result
        }

        /// Adds a view behind edges and vertices. Later backgrounds are farther back.
        public func graphBackground<Content: View>(@ViewBuilder _ content: @escaping (Proxy) -> Content) -> Self {
            var result = self
            result.backgrounds.append { AnyView(content($0)) }
            return result
        }
    }

    @MainActor
    final class DiagramCamera: ObservableObject {
        @Published private(set) var scale: CGFloat = 1
        @Published private(set) var offset: CGSize = .zero
        private(set) var size: CGSize = .zero
        private static let defaultRange: ClosedRange<CGFloat> = 0.05 ... 10
        private var range = DiagramCamera.defaultRange

        func configure(size: CGSize, zoom: ClosedRange<CGFloat>?) {
            self.size = size
            range = zoom ?? Self.defaultRange
            self.zoom(by: 1)
        }

        func clamped(_ value: CGFloat) -> CGFloat { min(max(value, range.lowerBound), range.upperBound) }

        func center(_ point: CGPoint, in bounds: CGRect, scale newScale: CGFloat?) {
            guard point.x.isFinite, point.y.isFinite, (newScale ?? scale).isFinite else { return }
            if let newScale { scale = clamped(newScale) }
            offset = CGSize(width: (bounds.midX - point.x) * scale, height: (bounds.midY - point.y) * scale)
        }

        func zoom(by factor: CGFloat) {
            guard factor.isFinite, factor > 0 else { return }
            let next = clamped(scale * factor)
            guard scale != next else { return }
            offset = translation(at: next)
            scale = next
        }

        func translation(at scale: CGFloat) -> CGSize {
            let ratio = scale / self.scale
            return CGSize(width: offset.width * ratio, height: offset.height * ratio)
        }

        func pan(by translation: CGSize) {
            offset = CGSize(width: offset.width + translation.width, height: offset.height + translation.height)
        }

        func reset() {
            scale = clamped(1)
            offset = .zero
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    @MainActor
    final class DiagramReaderState<Vertex: Hashable, Edge>: ObservableObject {
        @Published var proxy: GraphDiagramProxy<Vertex, Edge>?
        let camera = DiagramCamera()
        let sameEdges: ([Edge], [Edge]) -> Bool

        init() where Edge: Equatable {
            sameEdges = { $0 == $1 }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct DiagramObserver<Vertex: Hashable, Edge>: ViewModifier {
        let proxy: GraphDiagramProxy<Vertex, Edge>
        let reader: DiagramReaderState<Vertex, Edge>?

        // The reader rebuilds its content when it receives geometry. Publish
        // changes only, including new descriptors along otherwise identical paths.
        struct Snapshot: Equatable {
            let proxy: GraphDiagramProxy<Vertex, Edge>
            let reader: DiagramReaderState<Vertex, Edge>?
            let sameEdges: (([Edge], [Edge]) -> Bool)?

            static func == (lhs: Self, rhs: Self) -> Bool {
                guard lhs.reader === rhs.reader else { return false }
                guard let sameEdges = lhs.sameEdges else { return true }
                let a = lhs.proxy
                let b = rhs.proxy
                return a.bounds == b.bounds && a.vertices == b.vertices && a.frames == b.frames
                    && a.paths == b.paths && sameEdges(a.edges, b.edges)
            }
        }

        var snapshot: Snapshot { Snapshot(proxy: proxy, reader: reader, sameEdges: reader?.sameEdges) }

        func body(content: Content) -> some View {
            if let reader {
                content
                    .observeDiagramValue(snapshot) { reader.proxy = $0.proxy }
                    .onDisappear { reader.proxy = nil }
            } else {
                content
            }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension View {
        @ViewBuilder
        fileprivate func observeDiagramValue<Value: Equatable>(_ value: Value, perform action: @escaping (Value) -> Void) -> some View {
            if #available(macOS 14, iOS 17, tvOS 17, watchOS 10, *) {
                onChange(of: value, initial: true) { _, value in action(value) }
            } else {
                onAppear { action(value) }.onChange(of: value, perform: action)
            }
        }
    }

    enum DiagramReaderKey: EnvironmentKey {
        static var defaultValue: AnyObject? { nil }
    }

    extension EnvironmentValues {
        var diagramReader: AnyObject? {
            get { self[DiagramReaderKey.self] }
            set { self[DiagramReaderKey.self] = newValue }
        }
    }

    /// Shares geometry and viewport controls with a diagram and its surrounding controls.
    /// Place one diagram in each reader. The proxy is empty until the first layout pass.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct GraphDiagramReader<G: VertexListGraph & EdgeListGraph & IncidenceGraph, Content: View>: View
    where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Equatable {
        private typealias State = DiagramReaderState<G.VertexDescriptor, G.EdgeDescriptor>
        @StateObject private var state: State
        private let content: (GraphDiagram<G>.Proxy) -> Content

        /// Infers the descriptor types from the graph.
        public init(_ graph: G, @ViewBuilder content: @escaping (GraphDiagram<G>.Proxy) -> Content) {
            _state = StateObject(wrappedValue: State())
            self.content = content
        }

        public var body: some View {
            content(state.proxy ?? .init(vertices: [], edges: [], bounds: .zero, frames: [:], paths: [], camera: state.camera))
                .environment(\.diagramReader, state)
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct DiagramViewport<Content: View>: View {
        private struct Options: Equatable {
            let size: CGSize
            let zoom: ClosedRange<CGFloat>?
        }

        @ObservedObject var camera: DiagramCamera
        let zoom: ClosedRange<CGFloat>?
        let pan: Bool
        let content: Content
        @GestureState private var translation: CGSize = .zero
        @GestureState private var magnification: CGFloat = 1
        @Environment(\.layoutDirection) private var direction

        var body: some View {
            GeometryReader { proxy in
                let scale = camera.clamped(camera.scale * magnification)
                let offset = camera.translation(at: scale)
                let sign: CGFloat = direction == .rightToLeft ? -1 : 1
                ZStack {
                    #if !os(tvOS)
                        if pan {
                            Color.clear.contentShape(Rectangle())
                                .gesture(
                                    DragGesture().updating($translation) { value, state, _ in
                                        state = value.translation
                                    }.onEnded { value in
                                        camera.pan(by: CGSize(width: sign * value.translation.width, height: value.translation.height))
                                    }
                                )
                        }
                    #endif
                    content.fixedSize()
                        .scaleEffect(scale)
                        .offset(x: offset.width + sign * translation.width, y: offset.height + translation.height)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                .contentShape(Rectangle())
                .observeDiagramValue(Options(size: proxy.size, zoom: zoom)) { camera.configure(size: $0.size, zoom: $0.zoom) }
                #if !os(tvOS) && !os(watchOS)
                    .simultaneousGesture(
                        MagnificationGesture().updating($magnification) { value, state, _ in
                            state = value
                        }.onEnded { value in camera.zoom(by: value) },
                        including: zoom == nil ? .subviews : .all
                    )
                #endif
            }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        #if !os(tvOS) && !os(watchOS)
            /// Enables pinch zoom inside the available viewport. Supply a frame for an explicit viewport size.
            public func graphZoomable(_ range: ClosedRange<CGFloat> = 0.1 ... 5) -> Self {
                precondition(range.lowerBound > 0 && range.upperBound.isFinite)
                var result = self
                result.zoom = range
                return result
            }
        #endif

        #if !os(tvOS)
            /// Allows dragging empty space to pan the viewport.
            public func graphPannable(_ enabled: Bool = true) -> Self {
                var result = self
                result.pan = enabled
                return result
            }
        #endif
    }
#endif
