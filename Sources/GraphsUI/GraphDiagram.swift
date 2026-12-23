#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// A view that draws a graph.
    ///
    /// ```swift
    /// let modules = InlineGraph(edges: [("App", "Feed"), ("App", "Profile"), ("Feed", "Core"), ("Profile", "Core")])
    ///
    /// GraphDiagram(modules)
    /// ```
    ///
    /// Labels can be any views, for vertices and for edges:
    ///
    /// ```swift
    /// GraphDiagram(roads) { place in
    ///     Label(place, systemImage: "mappin")
    /// } edge: { road in
    ///     Text("\(roads[road]) min")
    /// }
    /// ```
    ///
    /// Everything else is up to the arrangement and the styles. They work like the styles of a button:
    ///
    /// ```swift
    /// GraphDiagram(modules, arrangement: .layered(toward: .trailing))
    ///     .graphVertexStyle(.filled(.blue.opacity(0.2), in: Capsule()))
    ///     .graphEdgeStyle(.line(.blue, routing: .stepped(), arrowhead: .triangle()))
    /// ```
    ///
    /// Write your own ``GraphVertexStyle``, ``GraphEdgeStyle`` or ``GraphDiagramStyle`` to change anything about the look. To make the look
    /// depend on the data, choose a style for each vertex or edge:
    ///
    /// ```swift
    /// GraphDiagram(modules)
    ///     .graphEdgeStyle { edge in .line(route.contains(edge) ? Color.orange : .gray) }
    /// ```
    ///
    /// The diagram takes the space that it needs. Put a large one in a `ScrollView([.horizontal, .vertical])`. When the graph changes inside
    /// `withAnimation`, the labels and lines move to their new positions.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphDiagram<Graph, VertexLabel: View, EdgeLabel: View>: View
    where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
        let graph: Graph
        let arrangement: GraphArrangement<Graph.VertexDescriptor>
        let vertexLabel: (Graph.VertexDescriptor) -> VertexLabel
        let edgeLabel: ((Graph.EdgeDescriptor) -> EdgeLabel)?

        private(set) var vertexStyle: ((Graph.VertexDescriptor) -> any GraphVertexStyle)?
        private(set) var edgeStyle: ((Graph.EdgeDescriptor) -> any GraphEdgeStyle)?
        private(set) var offset: ((Graph.VertexDescriptor) -> CGSize)?
        private(set) var vertexTransition = AnyTransition.opacity
        private(set) var edgeTransition = AnyTransition.opacity

        @Environment(\.graphStyles.diagram) private var style

        /// Creates a diagram with labels for vertices and edges.
        ///
        /// - Parameters:
        ///   - graph: The graph to draw.
        ///   - arrangement: Where the labels go. By default, in layers from top to bottom.
        ///   - vertex: The label of a vertex.
        ///   - edge: The label of an edge.
        public init(
            _ graph: Graph,
            arrangement: GraphArrangement<Graph.VertexDescriptor> = .layered(),
            @ViewBuilder vertex: @escaping (Graph.VertexDescriptor) -> VertexLabel,
            @ViewBuilder edge: @escaping (Graph.EdgeDescriptor) -> EdgeLabel
        ) {
            self.graph = graph
            self.arrangement = arrangement
            vertexLabel = vertex
            edgeLabel = edge
        }

        /// Creates a diagram with labels for vertices.
        ///
        /// - Parameters:
        ///   - graph: The graph to draw.
        ///   - arrangement: Where the labels go. By default, in layers from top to bottom.
        ///   - vertex: The label of a vertex.
        public init(
            _ graph: Graph,
            arrangement: GraphArrangement<Graph.VertexDescriptor> = .layered(),
            @ViewBuilder vertex: @escaping (Graph.VertexDescriptor) -> VertexLabel
        ) where EdgeLabel == EmptyView {
            self.graph = graph
            self.arrangement = arrangement
            vertexLabel = vertex
            edgeLabel = nil
        }

        /// Creates a diagram that shows the description of each vertex.
        ///
        /// - Parameters:
        ///   - graph: The graph to draw.
        ///   - arrangement: Where the labels go. By default, in layers from top to bottom.
        public init(_ graph: Graph, arrangement: GraphArrangement<Graph.VertexDescriptor> = .layered())
        where Graph.VertexDescriptor: CustomStringConvertible, VertexLabel == Text, EdgeLabel == EmptyView {
            self.init(graph, arrangement: arrangement) { Text(verbatim: $0.description) }
        }

        public var body: some View {
            let content = GraphDiagramStyleConfiguration.Content(content: AnyView(DiagramCore(diagram: self)))
            if let style {
                style.apply(to: .init(content: content, vertexCount: graph.vertexCount))
            } else {
                content
            }
        }
    }

    // MARK: - Styles for single vertices and edges

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Chooses a style for each vertex, for example to highlight a selection.
        ///
        /// ```swift
        /// GraphDiagram(modules)
        ///     .graphVertexStyle { module in .filled(module == selection ? Color.orange : .gray.opacity(0.2)) }
        /// ```
        ///
        /// Call it directly on the diagram. It takes precedence over a style for all vertices.
        public func graphVertexStyle<Style: GraphVertexStyle>(_ style: @escaping (Graph.VertexDescriptor) -> Style) -> Self {
            var diagram = self
            diagram.vertexStyle = { style($0) }
            return diagram
        }

        /// Chooses a style for each edge, for example to highlight a route.
        ///
        /// ```swift
        /// GraphDiagram(roads)
        ///     .graphEdgeStyle { road in .line(route.contains(road) ? Color.orange : .gray) }
        /// ```
        ///
        /// Call it directly on the diagram. It takes precedence over a style for all edges.
        public func graphEdgeStyle<Style: GraphEdgeStyle>(_ style: @escaping (Graph.EdgeDescriptor) -> Style) -> Self {
            var diagram = self
            diagram.edgeStyle = { style($0) }
            return diagram
        }

        /// Moves labels away from the position that the arrangement gives them. Their lines follow.
        ///
        /// Here people can pull a label. It returns when they let go:
        ///
        /// ```swift
        /// GraphDiagram(modules) { module in
        ///     Text(module).gesture(
        ///         DragGesture(coordinateSpace: .global)
        ///             .onChanged { offsets[module] = $0.translation }
        ///             .onEnded { _ in withAnimation { offsets[module] = nil } }
        ///     )
        /// }
        /// .vertexOffset { offsets[$0] ?? .zero }
        /// ```
        ///
        /// The size of the diagram stays the same.
        public func vertexOffset(_ offset: @escaping (Graph.VertexDescriptor) -> CGSize) -> Self {
            var diagram = self
            diagram.offset = offset
            return diagram
        }

        /// Sets how vertices and edges appear and disappear when the graph changes inside `withAnimation`. They fade by default.
        public func transitions(vertices: AnyTransition = .opacity, edges: AnyTransition = .opacity) -> Self {
            var diagram = self
            diagram.vertexTransition = vertices
            diagram.edgeTransition = edges
            return diagram
        }
    }
#endif
