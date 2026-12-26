#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// A diagram of a finite graph, with one SwiftUI view per vertex and edge.
    ///
    ///     let route = InlineGraph(edges: [("Bath", "Bristol"), ("Bristol", "Cardiff")])
    ///     GraphDiagram(route)
    ///
    /// Give the diagram a selection binding to make vertices selectable, or
    /// supply your own controls in the vertex builder. Apply
    /// `graphDiagramStyle(_:)` to share a style across diagrams.
    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    public struct GraphDiagram<G: VertexListGraph & EdgeListGraph & IncidenceGraph>: View
    where G.VertexDescriptor: Hashable {
        /// The graph's vertex descriptor.
        public typealias Vertex = G.VertexDescriptor
        /// The graph's edge descriptor.
        public typealias Edge = G.EdgeDescriptor

        private let data: DiagramData<Vertex, Edge>
        private let placement: GraphDiagramPlacement
        private let selection: Binding<Vertex?>?
        private let vertex: (Vertex) -> AnyView
        private let hasEdgeLabel: Bool
        private let edge: (Edge) -> AnyView
        private var outline: ((Vertex) -> AnyShape)?
        private var vertexColor: ((Vertex) -> Color?)?
        private var edgeColor: ((Edge) -> Color?)?
        @Environment(\.graphDiagramStyle) private var style

        /// Displays the graph's vertex list and edge list in the given layout.
        ///
        /// The default vertex label describes its descriptor. Edges have no
        /// label by default. An edge without two listed endpoints is omitted.
        /// The diagram reads the graph once at initialization.
        public init(
            _ graph: G,
            layout: GraphDiagramLayout<Vertex> = .automatic,
            selection: Binding<Vertex?>? = nil
        ) {
            self.init(graph, layout: layout, selection: selection, vertex: { Text(verbatim: String(describing: $0)) })
        }

        /// Displays custom vertex labels without edge labels.
        public init<VertexLabel: View>(
            _ graph: G,
            layout: GraphDiagramLayout<Vertex> = .automatic,
            selection: Binding<Vertex?>? = nil,
            @ViewBuilder vertex: @escaping (Vertex) -> VertexLabel
        ) {
            self.init(graph, layout: layout, selection: selection, vertex: vertex, edge: { _ in EmptyView() })
        }

        /// Displays custom edge labels with the default vertex labels.
        /// Use the explicit `edge:` label. A single trailing closure describes a vertex.
        @_disfavoredOverload
        public init<EdgeLabel: View>(
            _ graph: G,
            layout: GraphDiagramLayout<Vertex> = .automatic,
            selection: Binding<Vertex?>? = nil,
            @ViewBuilder edge: @escaping (Edge) -> EdgeLabel
        ) {
            self.init(graph, layout: layout, selection: selection, vertex: { Text(verbatim: String(describing: $0)) }, edge: edge)
        }

        /// Displays views built from the vertex and edge descriptors.
        public init<VertexLabel: View, EdgeLabel: View>(
            _ graph: G,
            layout: GraphDiagramLayout<Vertex> = .automatic,
            selection: Binding<Vertex?>? = nil,
            @ViewBuilder vertex: @escaping (Vertex) -> VertexLabel,
            @ViewBuilder edge: @escaping (Edge) -> EdgeLabel
        ) {
            let data = DiagramData(graph)
            self.data = data
            self.placement = data.placement(layout)
            self.selection = selection
            self.vertex = { AnyView(vertex($0)) }
            self.hasEdgeLabel = EdgeLabel.self != EmptyView.self
            self.edge = { AnyView(edge($0)) }
        }

        /// Supplies a centered convex outline for each vertex. Use it when the
        /// vertex builder draws several different shapes within one diagram.
        public func vertexShape<S: Shape>(_ shape: @escaping (Vertex) -> S) -> Self {
            var result = self
            result.outline = { AnyShape(shape($0)) }
            return result
        }

        /// Supplies a tint for each vertex. Return nil to keep the inherited tint.
        public func vertexTint(_ color: @escaping (Vertex) -> Color?) -> Self {
            var result = self
            result.vertexColor = color
            return result
        }

        /// Supplies a tint for each edge. Return nil to keep the style's usual treatment.
        public func edgeTint(_ color: @escaping (Edge) -> Color?) -> Self {
            var result = self
            result.edgeColor = color
            return result
        }

        /// The styled vertices and their connections.
        public var body: some View {
            styled(style)
        }

        private func styled<S: GraphDiagramStyle>(_ style: S) -> AnyView {
            AnyView(Contents(diagram: self, style: style))
        }

        private struct Contents<Style: GraphDiagramStyle>: View {
            let diagram: GraphDiagram
            var style: Style
            @Environment(\.graphEdgeRouting) private var routing
            @Environment(\.layoutDirection) private var direction

            var body: some View {
                let vertices = diagram.data.vertices
                DiagramPlacementLayout(placement: diagram.placement) {
                    ForEach(Array(vertices.enumerated()), id: \.element) { index, vertex in
                        vertexView(vertex, degree: diagram.data.degrees[index])
                            .anchorPreference(key: VertexBounds.self, value: .bounds) { [index: $0] }
                    }
                }
                .backgroundPreferenceValue(VertexBounds.self) { anchors in
                    GeometryReader { proxy in
                        ForEach(diagram.data.edges.indices, id: \.self) { index in
                            let edge = diagram.placement.routes[index]
                            if let source = anchors[edge.source], let destination = anchors[edge.destination] {
                                edgeView(edge, descriptor: diagram.data.edges[index], from: frame(source, in: proxy), to: frame(destination, in: proxy))
                            }
                        }
                    }
                }
                .transformPreference(VertexBounds.self) { $0 = [:] }
            }

            // Anchors resolve from the leading edge. Paths use a fixed top-left origin.
            private func frame(_ anchor: Anchor<CGRect>, in proxy: GeometryProxy) -> CGRect {
                var frame = proxy[anchor]
                if direction == .rightToLeft { frame.origin.x = proxy.size.width - frame.maxX }
                return frame
            }

            @ViewBuilder
            private func vertexView(_ vertex: Vertex, degree: Int) -> some View {
                let selected = diagram.selection?.wrappedValue == vertex
                let configuration = GraphDiagramVertexConfiguration(
                    label: diagram.vertex(vertex),
                    isSelected: selected,
                    degree: degree,
                    tint: diagram.vertexColor?(vertex)
                )
                if let selection = diagram.selection {
                    Button {
                        selection.wrappedValue = selected ? nil : vertex
                    } label: {
                        style.makeVertex(configuration: configuration)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                } else {
                    ZStack { style.makeVertex(configuration: configuration) }
                }
            }

            private func edgeView(_ edge: GraphDiagramConnection, descriptor: Edge, from source: CGRect, to destination: CGRect) -> some View {
                let resolvedRouting = routing ?? diagram.placement.routing ?? style.edgeRouting
                let route = EdgeRoute(
                    source: source,
                    destination: destination,
                    lane: edge.lane,
                    isLoop: edge.source == edge.destination,
                    bypass: edge.bypass,
                    axis: diagram.placement.axis,
                    routing: resolvedRouting,
                    outline: diagram.outline?(diagram.data.vertices[edge.source]) ?? AnyShape(style.vertexShape),
                    destinationOutline: diagram.outline?(diagram.data.vertices[edge.destination])
                )
                let selected = diagram.selection?.wrappedValue
                let vertices = diagram.data.vertices
                return style.makeEdge(
                    configuration: .init(
                        label: diagram.edge(descriptor),
                        hasLabel: diagram.hasEdgeLabel,
                        source: source,
                        destination: destination,
                        path: route.path,
                        shaft: diagram.data.isDirected ? route.shaft : route.path,
                        arrowhead: diagram.data.isDirected ? route.arrowhead : nil,
                        midpoint: diagram.data.isDirected ? route.shaftMidpoint : route.midpoint,
                        pathMidpoint: route.midpoint,
                        isIncidentToSelection: selected == vertices[edge.source] || selected == vertices[edge.destination],
                        tint: diagram.edgeColor?(descriptor),
                        routing: resolvedRouting,
                        isLoop: edge.source == edge.destination,
                        parallelIndex: edge.parallelIndex,
                        parallelCount: edge.parallelCount
                    )
                )
            }
        }
    }

    private enum VertexBounds: PreferenceKey {
        static var defaultValue: [Int: Anchor<CGRect>] { [:] }

        static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
            value.merge(nextValue()) { _, new in new }
        }
    }
#endif
