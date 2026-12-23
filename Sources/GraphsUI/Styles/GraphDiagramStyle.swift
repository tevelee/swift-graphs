#if canImport(SwiftUI)
    import SwiftUI

    /// The structure and appearance of a ``GraphDiagram``.
    ///
    /// A diagram style works like a `ButtonStyle`. The diagram provides its vertices and edges as views, and the style puts them wherever it
    /// wants, in stacks, grids or any other container:
    ///
    /// ```swift
    /// struct ColumnStyle: GraphDiagramStyle {
    ///     func makeBody(configuration: Configuration) -> some View {
    ///         VStack(spacing: 40) { configuration.vertices }
    ///             .graphBackground { _ in configuration.edges }
    ///     }
    /// }
    ///
    /// GraphDiagram(modules).graphDiagramStyle(ColumnStyle())
    /// ```
    ///
    /// The lines find the vertices by themselves, also after an `offset`, in a scroll view or during an animation.
    ///
    /// Vertices and edges are collections too. Go through them to add views, gestures or transitions to each one:
    ///
    /// ```swift
    /// struct DraggableStyle: GraphDiagramStyle {
    ///     @State private var offsets: [AnyHashable: CGSize] = [:]
    ///
    ///     func makeBody(configuration: Configuration) -> some View {
    ///         configuration.vertices.arranged(by: .layered) { vertex in
    ///             vertex
    ///                 .offset(offsets[vertex.id] ?? .zero)
    ///                 .gesture(
    ///                     DragGesture(coordinateSpace: .global)
    ///                         .onChanged { offsets[vertex.id] = $0.translation }
    ///                         .onEnded { _ in withAnimation { offsets[vertex.id] = nil } }
    ///                 )
    ///         }
    ///         .graphBackground { _ in configuration.edges }
    ///     }
    /// }
    /// ```
    ///
    /// The built-in styles, such as ``layered``, consist of the same parts. See ``ArrangedGraphDiagramStyle``.
    ///
    /// To decorate a diagram whatever its style, show ``GraphDiagramStyleConfiguration/content``.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    @MainActor
    public protocol GraphDiagramStyle: DynamicProperty {
        /// The view of a diagram.
        associatedtype Body: View

        /// The parts of a diagram.
        typealias Configuration = GraphDiagramStyleConfiguration

        /// Creates the view of a diagram.
        @ViewBuilder
        func makeBody(configuration: Configuration) -> Body
    }

    /// The parts of a diagram that a ``GraphDiagramStyle`` puts together.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphDiagramStyleConfiguration {
        /// The vertices, as one view for each.
        public let vertices: Vertices

        /// The edges, as one view for each. They draw themselves in `graphBackground` and
        /// `graphOverlay`.
        public let edges: Edges

        /// The diagram in the style that is set outside this one, or in layers.
        ///
        /// Use it for a style that adds something to any other style, or only sets colors:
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
        /// GraphDiagram(modules)
        ///     .graphDiagramStyle(BlueprintStyle())
        ///     .graphDiagramStyle(.circular())
        /// ```
        public var content: Content { Content(vertices: vertices, edges: edges) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyleConfiguration {
        /// A vertex of the diagram. It is a view with the label in the current ``GraphVertexStyle``.
        public struct Vertex: Identifiable {
            /// The vertex of the graph. Use `id.base as? String` to get back a vertex of type `String`.
            public let id: AnyHashable

            /// The number of edges that lead to the vertex.
            public let incomingCount: Int

            /// The number of edges that leave the vertex.
            public let outgoingCount: Int

            /// What ``GraphDiagram/vertexAction(_:)`` does for this vertex, or nil if the diagram has no action.
            public let action: (() -> Void)?

            let label: GraphVertexStyleConfiguration.Label
            let style: (any GraphVertexStyle)?
        }

        /// An edge of the diagram. It is a view with the line and label in the current ``GraphEdgeStyle``.
        ///
        /// The view takes the space of the whole diagram, and shows nothing outside `graphBackground` and
        /// `graphOverlay`.
        public struct Edge: Identifiable {
            /// Tells apart the edges of a diagram, also those between the same two vertices.
            public struct ID: Hashable {
                /// The vertex the edge leaves.
                public let source: AnyHashable
                /// The vertex the edge enters.
                public let destination: AnyHashable
                /// The number of edges before this one that have the same source and destination.
                public let occurrence: Int
            }

            /// Tells the edge apart from the others. It stays the same when other edges come and go.
            public let id: ID

            /// Whether the edge has a direction. It is false in an undirected graph.
            public let isDirected: Bool

            /// What ``GraphDiagram/edgeAction(_:)`` does for this edge, or nil if the diagram has no action.
            public let action: (() -> Void)?

            let lane: Lane
            let label: GraphEdgeStyleConfiguration.Label?
            let style: (any GraphEdgeStyle)?

            /// The vertex the edge leaves. Use `source.base as? String` to get back a vertex of type `String`.
            public var source: AnyHashable { id.source }

            /// The vertex the edge enters.
            public var destination: AnyHashable { id.destination }

            /// Whether the edge leads back to the vertex it leaves.
            public var isLoop: Bool { source == destination }
        }

        /// The vertices of a diagram, in the order of the graph.
        ///
        /// It is a view that you can put into any container, and a collection of the single vertices.
        public struct Vertices: RandomAccessCollection {
            private let elements: [Vertex]
            let edges: [Edge]

            init(_ elements: [Vertex], edges: [Edge]) {
                self.elements = elements
                self.edges = edges
            }

            public var startIndex: Int { 0 }
            public var endIndex: Int { elements.count }
            public subscript(position: Int) -> Vertex { elements[position] }

            /// Some of the vertices, for example to arrange each group of them on its own.
            public func filter(_ isIncluded: (Vertex) throws -> Bool) rethrows -> Vertices { try Vertices(elements.filter(isIncluded), edges: edges) }
        }

        /// The edges of a diagram, in the order of the graph.
        ///
        /// It is a view for `graphBackground` and `graphOverlay`, and a collection of
        /// the single edges.
        public struct Edges: RandomAccessCollection {
            private let elements: [Edge]

            init(_ elements: [Edge]) { self.elements = elements }

            public var startIndex: Int { 0 }
            public var endIndex: Int { elements.count }
            public subscript(position: Int) -> Edge { elements[position] }
        }

        /// A diagram in the next style.
        public struct Content {
            let vertices: Vertices
            let edges: Edges

            @Environment(\.graphStyles.diagrams) private var styles

            init(vertices: Vertices, edges: Edges) {
                self.vertices = vertices
                self.edges = edges
            }
        }
    }

    // MARK: - Views

    // The conformances are in extensions, because a type that is declared as a view belongs to the main actor. Collections must not.

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyleConfiguration.Vertices: View {
        public var body: some View { ForEach(self) { $0 } }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyleConfiguration.Edges: View {
        public var body: some View { ZStack { ForEach(self) { $0 } } }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyleConfiguration.Content: View {
        public var body: some View {
            let style = styles.last ?? ArrangedGraphDiagramStyle(layout: LayeredGraphLayout())
            style.apply(to: .init(vertices: vertices, edges: edges))
                // The next style is the one around this one.
                .environment(\.graphStyles.diagrams, styles.dropLast())
        }
    }

    // MARK: - Built-in styles

    /// Arranges the vertices with a ``GraphLayout``, and draws the edges behind them.
    ///
    /// This is the whole style. Copy it to your own one to change any part:
    ///
    /// ```swift
    /// func makeBody(configuration: Configuration) -> some View {
    ///     configuration.vertices.arranged(by: layout)
    ///         .graphBackground { _ in configuration.edges }
    /// }
    /// ```
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct ArrangedGraphDiagramStyle<Arrangement: GraphLayout>: GraphDiagramStyle {
        private let layout: Arrangement

        /// Creates a style from a layout.
        public init(layout: Arrangement) { self.layout = layout }

        public func makeBody(configuration: Configuration) -> some View {
            configuration.vertices.arranged(by: layout)
                .graphBackground { _ in configuration.edges }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle {
        /// Arranges the vertices with a layout of your own.
        public static func arranged<Arrangement>(by layout: Arrangement) -> Self where Self == ArrangedGraphDiagramStyle<Arrangement> {
            .init(layout: layout)
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == ArrangedGraphDiagramStyle<LayeredGraphLayout> {
        /// Puts each vertex below everything that leads to it. This is the default.
        public static var layered: Self { .init(layout: .layered) }

        /// Puts each vertex below everything that leads to it, or on another side of your choice.
        ///
        /// - Parameters:
        ///   - edge: The side to which the edges point. Leading and trailing follow the reading direction.
        ///   - spacing: The space between neighbors in a layer.
        ///   - layerSpacing: The space between two layers. The lines and arrowheads need some of it.
        ///   - alignment: Where a vertex goes if another one in its layer is larger.
        ///   - spreadsLines: Whether lines meet a vertex next to each other, rather than all in the middle.
        /// - Returns: A style that uses a ``LayeredGraphLayout``.
        public static func layered(
            toward edge: Edge = .bottom,
            spacing: CGFloat = 24,
            layerSpacing: CGFloat = 48,
            alignment: LayeredGraphLayout.Alignment = .center,
            spreadsLines: Bool = false
        ) -> Self {
            .init(layout: .layered(toward: edge, spacing: spacing, layerSpacing: layerSpacing, alignment: alignment, spreadsLines: spreadsLines))
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == ArrangedGraphDiagramStyle<CircularGraphLayout> {
        /// Puts the vertices on a circle, clockwise in the order of the graph. The first one is at the top.
        ///
        /// - Parameter spacing: The space between neighbors. The circle is as small as it allows.
        /// - Returns: A style that uses a ``CircularGraphLayout``.
        public static func circular(spacing: CGFloat = 24) -> Self { .init(layout: .circular(spacing: spacing)) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyle where Self == ArrangedGraphDiagramStyle<FixedGraphLayout> {
        /// Puts each vertex at a position of your choice, such as a place on a map.
        ///
        /// - Parameter positions: The center of each vertex, measured from the top left corner of the diagram.
        /// - Returns: A style that uses a ``FixedGraphLayout``.
        public static func fixed(_ positions: [some Hashable: CGPoint]) -> Self { .init(layout: .fixed(positions)) }
    }
#endif
