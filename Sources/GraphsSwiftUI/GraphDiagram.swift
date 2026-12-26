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
        private let placement: DiagramPlacement
        private let selection: Binding<Vertex?>?
        private let vertex: (Vertex) -> AnyView
        private let edge: (Edge) -> AnyView
        @Environment(\.graphDiagramStyle) private var style

        /// Displays the graph's vertex list and edge list in the given layout.
        ///
        /// The default vertex label describes its descriptor. Edges have no
        /// label by default. An edge without two listed endpoints is omitted.
        /// The diagram reads the graph once at initialization.
        public init(
            _ graph: G,
            layout: GraphDiagramLayout<Vertex> = .layered(),
            selection: Binding<Vertex?>? = nil
        ) {
            self.init(graph, layout: layout, selection: selection, vertex: { Text(verbatim: String(describing: $0)) })
        }

        /// Displays custom vertex labels without edge labels.
        public init<VertexLabel: View>(
            _ graph: G,
            layout: GraphDiagramLayout<Vertex> = .layered(),
            selection: Binding<Vertex?>? = nil,
            @ViewBuilder vertex: @escaping (Vertex) -> VertexLabel
        ) {
            self.init(graph, layout: layout, selection: selection, vertex: vertex, edge: { _ in EmptyView() })
        }

        /// Displays views built from the vertex and edge descriptors.
        public init<VertexLabel: View, EdgeLabel: View>(
            _ graph: G,
            layout: GraphDiagramLayout<Vertex> = .layered(),
            selection: Binding<Vertex?>? = nil,
            @ViewBuilder vertex: @escaping (Vertex) -> VertexLabel,
            @ViewBuilder edge: @escaping (Edge) -> EdgeLabel
        ) {
            let data = DiagramData(graph)
            self.data = data
            self.placement = data.placement(layout)
            self.selection = selection
            self.vertex = { AnyView(vertex($0)) }
            self.edge = { AnyView(edge($0)) }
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

            var body: some View {
                let vertices = diagram.data.vertices
                diagram.placement {
                    ForEach(Array(vertices.enumerated()), id: \.element) { index, vertex in
                        vertexView(vertex)
                            .anchorPreference(key: VertexBounds.self, value: .bounds) { [index: $0] }
                    }
                }
                .backgroundPreferenceValue(VertexBounds.self) { anchors in
                    GeometryReader { proxy in
                        ForEach(diagram.data.edges.indices, id: \.self) { index in
                            let edge = diagram.placement.routes[index]
                            if let source = anchors[edge.source], let destination = anchors[edge.destination] {
                                edgeView(edge, label: diagram.edge(diagram.data.edges[index]), from: proxy[source], to: proxy[destination])
                            }
                        }
                    }
                }
                .transformPreference(VertexBounds.self) { $0 = [:] }
            }

            @ViewBuilder
            private func vertexView(_ vertex: Vertex) -> some View {
                let selected = diagram.selection?.wrappedValue == vertex
                let configuration = GraphDiagramVertexConfiguration(label: diagram.vertex(vertex), isSelected: selected)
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

            private func edgeView(_ edge: DiagramConnection, label: AnyView, from source: CGRect, to destination: CGRect) -> some View {
                let route = edge.route(from: source, to: destination)
                let selected = diagram.selection?.wrappedValue
                let vertices = diagram.data.vertices
                return style.makeEdge(
                    configuration: .init(
                        label: label,
                        source: source,
                        destination: destination,
                        path: route.path,
                        arrowhead: diagram.data.isDirected ? route.arrowhead : nil,
                        midpoint: route.midpoint,
                        isIncidentToSelection: selected == vertices[edge.source] || selected == vertices[edge.destination]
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
