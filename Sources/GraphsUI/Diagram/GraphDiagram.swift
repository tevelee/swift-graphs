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
    /// Everything else is up to three styles, which work like the style of a button. One draws a vertex, one draws an edge, and one puts all of
    /// them together:
    ///
    /// ```swift
    /// GraphDiagram(modules)
    ///     .graphDiagramStyle(.layered(toward: .trailing))
    ///     .graphVertexStyle(.filled(.blue.opacity(0.2), in: Capsule()))
    ///     .graphEdgeStyle(.line(.blue, routing: .stepped(), arrowhead: .triangle()))
    /// ```
    ///
    /// Write your own ``GraphDiagramStyle``, ``GraphVertexStyle`` or ``GraphEdgeStyle`` to change anything. A diagram style gets the vertices and
    /// edges as views, and can put them into stacks, grids and any other container:
    ///
    /// ```swift
    /// struct ColumnStyle: GraphDiagramStyle {
    ///     func makeBody(configuration: Configuration) -> some View {
    ///         VStack(spacing: 40) { configuration.vertices }
    ///             .graphBackground { _ in configuration.edges }
    ///     }
    /// }
    /// ```
    ///
    /// To make the look depend on the data, choose a style for each vertex or edge:
    ///
    /// ```swift
    /// GraphDiagram(modules)
    ///     .graphEdgeStyle { edge in .line(route.contains(edge) ? Color.orange : .gray) }
    /// ```
    ///
    /// The diagram takes the space that it needs. Put a large one in a `ScrollView([.horizontal, .vertical])`. When the graph changes inside
    /// `withAnimation`, the vertices and lines move to their new positions.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphDiagram<Graph, VertexLabel: View, EdgeLabel: View>: View
    where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
        let graph: Graph
        let vertexLabel: (Graph.VertexDescriptor) -> VertexLabel
        let edgeLabel: ((Graph.EdgeDescriptor) -> EdgeLabel)?

        private(set) var vertexStyle: ((Graph.VertexDescriptor) -> any GraphVertexStyle)?
        private(set) var edgeStyle: ((Graph.EdgeDescriptor) -> any GraphEdgeStyle)?
        private(set) var vertexAction: ((Graph.VertexDescriptor) -> Void)?
        private(set) var edgeAction: ((Graph.EdgeDescriptor) -> Void)?

        @Environment(\.graphStyles.diagrams) private var styles
        @Environment(\.layoutDirection) private var layoutDirection

        /// Creates a diagram with labels for vertices and edges.
        ///
        /// - Parameters:
        ///   - graph: The graph to draw.
        ///   - vertex: The label of a vertex.
        ///   - edge: The label of an edge.
        public init(
            _ graph: Graph,
            @ViewBuilder vertex: @escaping (Graph.VertexDescriptor) -> VertexLabel,
            @ViewBuilder edge: @escaping (Graph.EdgeDescriptor) -> EdgeLabel
        ) {
            self.graph = graph
            vertexLabel = vertex
            edgeLabel = edge
        }

        /// Creates a diagram with labels for vertices.
        ///
        /// - Parameters:
        ///   - graph: The graph to draw.
        ///   - vertex: The label of a vertex.
        public init(
            _ graph: Graph,
            @ViewBuilder vertex: @escaping (Graph.VertexDescriptor) -> VertexLabel
        ) where EdgeLabel == EmptyView {
            self.graph = graph
            vertexLabel = vertex
            edgeLabel = nil
        }

        /// Creates a diagram that shows the description of each vertex.
        ///
        /// - Parameter graph: The graph to draw.
        public init(_ graph: Graph)
        where Graph.VertexDescriptor: CustomStringConvertible, VertexLabel == Text, EdgeLabel == EmptyView {
            self.init(graph) { Text(verbatim: $0.description) }
        }

        public var body: some View {
            let edges = edges()
            GraphDiagramStyleConfiguration.Content(vertices: vertices(edges), edges: .init(edges))
                // The label of a vertex can contain a diagram.
                .environment(\.isInGraphVertex, false)
        }

        @MainActor
        private func vertices(_ edges: [GraphDiagramStyleConfiguration.Edge]) -> GraphDiagramStyleConfiguration.Vertices {
            let incoming = Dictionary(edges.map { ($0.destination, 1) }, uniquingKeysWith: +)
            let outgoing = Dictionary(edges.map { ($0.source, 1) }, uniquingKeysWith: +)
            var known: Set<Graph.VertexDescriptor> = []
            let vertices = graph.vertices().filter { known.insert($0).inserted }.map { vertex in
                let id = AnyHashable(vertex)
                return GraphDiagramStyleConfiguration.Vertex(
                    id: id,
                    incomingCount: incoming[id] ?? 0,
                    outgoingCount: outgoing[id] ?? 0,
                    action: vertexAction.map { action in { action(vertex) } },
                    label: .init(content: label(vertexLabel(vertex))),
                    style: vertexStyle?(vertex)
                )
            }
            return .init(vertices, edges: edges)
        }

        @MainActor
        func edges() -> [GraphDiagramStyleConfiguration.Edge] {
            let isDirected = !((graph as? any UndirectedIncidenceGraph)?.exposesBothIncidences ?? false)
            // Descriptors can be equal, or change when an edge before them is removed. These follow an edge through an animation.
            var occurrences: [[AnyHashable]: Int] = [:]
            var pairs: [Set<AnyHashable>: (first: AnyHashable, count: Int)] = [:]
            var edges: [(descriptor: Graph.EdgeDescriptor, id: GraphDiagramStyleConfiguration.Edge.ID, lane: Int)] = []
            for edge in graph.edges() {
                guard let from = graph.source(of: edge), let to = graph.destination(of: edge) else { continue }
                let (source, destination) = (AnyHashable(from), AnyHashable(to))
                let occurrence = occurrences[[source, destination], default: 0]
                occurrences[[source, destination]] = occurrence + 1
                let pair = pairs[[source, destination]] ?? (source, 0)
                pairs[[source, destination]] = (pair.first, pair.count + 1)
                edges.append((edge, .init(source: source, destination: destination, occurrence: occurrence), pair.count))
            }
            return edges.map { edge in
                let pair = pairs[[edge.id.source, edge.id.destination]]
                return GraphDiagramStyleConfiguration.Edge(
                    id: edge.id,
                    isDirected: isDirected,
                    action: edgeAction.map { action in { action(edge.descriptor) } },
                    lane: Lane(index: edge.lane, count: pair?.count ?? 1, isForward: edge.id.source == pair?.first),
                    label: edgeLabel.map { .init(content: label($0(edge.descriptor))) },
                    style: edgeStyle?(edge.descriptor)
                )
            }
        }

        /// A diagram style can change the environment for its own purposes. Labels keep the one that surrounds the diagram.
        @MainActor
        private func label(_ content: some View) -> AnyView {
            AnyView(content.environment(\.graphStyles.diagrams, styles).environment(\.layoutDirection, layoutDirection))
        }
    }

    // MARK: - Single vertices and edges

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

        /// Lets people act on a vertex, for example to select it.
        ///
        /// ```swift
        /// GraphDiagram(modules)
        ///     .vertexAction { module in selection = module }
        /// ```
        ///
        /// Call it directly on the diagram. The built-in styles turn each vertex into a button. Your own ``GraphVertexStyle`` or
        /// ``GraphDiagramStyle`` gets the action in its configuration, and can call it for any gesture.
        public func vertexAction(_ action: @escaping (Graph.VertexDescriptor) -> Void) -> Self {
            var diagram = self
            diagram.vertexAction = action
            return diagram
        }

        /// Lets people act on an edge, for example to select it.
        ///
        /// ```swift
        /// GraphDiagram(roads)
        ///     .edgeAction { road in selection = road }
        /// ```
        ///
        /// Call it directly on the diagram. The built-in style turns each line into a button. Your own ``GraphEdgeStyle`` or
        /// ``GraphDiagramStyle`` gets the action in its configuration, and can call it for any gesture.
        public func edgeAction(_ action: @escaping (Graph.EdgeDescriptor) -> Void) -> Self {
            var diagram = self
            diagram.edgeAction = action
            return diagram
        }
    }
#endif
