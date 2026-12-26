#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// A diagram of a finite graph, with one SwiftUI view per vertex and edge.
    ///
    ///     let route = InlineGraph(edges: [("Bath", "Bristol"), ("Bristol", "Cardiff")])
    ///     GraphDiagram(route)
    ///
    /// Each distinct vertex appears once, in first encounter order.
    /// Parallel edges retain their individual positions in the edge list.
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

        let data: DiagramData<Vertex, Edge>
        private let placement: GraphDiagramPlacement
        var highlights = GraphHighlights<Vertex, Edge>()
        var interaction: GraphInteraction<Vertex, Edge>
        var overlays: [(Proxy) -> AnyView] = []
        var backgrounds: [(Proxy) -> AnyView] = []
        var zoom: ClosedRange<CGFloat>?
        var pan = false
        var ports: ((Edge) -> GraphEdgePorts?)?
        var labelPosition: ((Edge) -> GraphEdgeLabelPosition)?
        var annotations: [(anchor: DiagramAnnotation, label: () -> AnyView)] = []
        var labelObstacles: [EdgeLabelPlan.Obstacles] = []
        var vertexTransition: AnyTransition = .opacity
        var edgeTransition: AnyTransition = .opacity
        private let vertex: (Vertex) -> AnyView
        private let hasEdgeLabel: Bool
        private let edge: (Edge) -> AnyView
        private var outline: ((Vertex) -> AnyShape)?
        private var vertexColor: ((Vertex) -> Color?)?
        private var edgeColor: ((Edge) -> Color?)?
        @Environment(\.graphDiagramStyle) private var style
        @Environment(\.graphVertexStyle) private var verticesStyle
        @Environment(\.graphEdgeStyle) private var edgesStyle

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
            self.interaction = GraphInteraction()
            self.interaction.vertexSelection = selection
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
            let vertex: any GraphVertexStyle = verticesStyle ?? style
            let edge: any GraphEdgeStyle = edgesStyle ?? style
            return styled(vertex, edge)
        }

        private func styled<V: GraphVertexStyle, E: GraphEdgeStyle>(_ vertex: V, _ edge: E) -> AnyView {
            AnyView(Contents(diagram: self, vertexStyle: vertex, edgeStyle: edge))
        }

        private struct Contents<V: GraphVertexStyle, E: GraphEdgeStyle>: View {
            let diagram: GraphDiagram
            var vertexStyle: V
            var edgeStyle: E
            @Environment(\.graphArrow) private var arrow
            @Environment(\.graphEdgeRouting) private var routing
            @Environment(\.layoutDirection) private var direction

            @Namespace private var space
            @StateObject private var camera = DiagramCamera()
            @Environment(\.diagramReader) private var reader
            private var state: DiagramReaderState<Vertex, Edge>? { reader as? DiagramReaderState<Vertex, Edge> }
            private var activeCamera: DiagramCamera { state?.camera ?? camera }

            var body: some View {
                if state != nil || diagram.pan || diagram.zoom != nil {
                    DiagramViewport(camera: activeCamera, zoom: diagram.zoom, pan: diagram.pan, content: diagramContent)
                } else {
                    diagramContent
                }
            }

            private typealias Bounds = DiagramBounds<Vertex>

            private var labelPlan: EdgeLabelPlan? {
                guard diagram.hasEdgeLabel, let position = diagram.labelPosition else { return nil }
                return EdgeLabelPlan(
                    positions: diagram.data.edges.map(position),
                    terminals: diagram.data.edges.indices.map { terminals(at: $0) },
                    directed: diagram.data.isDirected,
                    outlines: diagram.data.vertices.map { diagram.outline?($0) ?? AnyShape(vertexStyle.vertexShape) },
                    routing: activeRoute.routing,
                    annotations: diagram.annotations.map(\.anchor),
                    obstacles: diagram.labelObstacles
                )
            }

            var activeRoute = RouteBlend(.direct)

            private var diagramContent: some View {
                let target = routing ?? RouteBlend(diagram.placement.routing ?? edgeStyle.edgeRouting)
                return AnimatedRoutes(animatableData: target.weights) { route in
                    var frame = self
                    frame.activeRoute = route
                    return frame.layers
                }
            }

            private var layers: some View {
                let vertices = diagram.data.vertices
                let labels = labelPlan
                return DiagramPlacementLayout(placement: diagram.placement, labels: labels) {
                    ForEach(Array(vertices.enumerated()), id: \.element) { index, vertex in
                        vertexView(vertex, degree: diagram.data.degrees[index])
                            .anchorPreference(key: Bounds.self, value: .bounds) { [.vertex(vertex): $0] }
                            .modifier(diagram.interaction.movement(of: vertex, in: space))
                            .transition(diagram.vertexTransition)
                    }
                    if labels != nil {
                        ForEach(Array(diagram.data.edgeIDs.enumerated()), id: \.element) { index, id in
                            ZStack { diagram.edge(diagram.data.edges[index]) }
                                .font(.caption).fixedSize()
                                .hidden().accessibilityHidden(true).allowsHitTesting(false)
                                .anchorPreference(key: Bounds.self, value: .bounds) { [.label(id): $0] }
                        }
                        ForEach(diagram.annotations.indices, id: \.self) { index in
                            ZStack { diagram.annotations[index].label() }
                                .fixedSize().hidden().accessibilityHidden(true).allowsHitTesting(false)
                                .anchorPreference(key: Bounds.self, value: .bounds) { [.annotation(index): $0] }
                        }
                    }
                }
                .backgroundPreferenceValue(Bounds.self) { anchors in
                    GeometryReader { geometry in
                        let (proxy, routes) = resolve(anchors, in: geometry)
                        let placements = labels?.resolve(
                            routes,
                            frames: vertices.map { proxy.frames[$0] ?? .null },
                            sizes: diagram.data.edgeIDs.map { id in anchors[.label(id)].map { geometry[$0].size } ?? .zero }
                                + diagram.annotations.indices.map { index in anchors[.annotation(index)].map { geometry[$0].size } ?? .zero },
                            bounds: proxy.bounds
                        )
                        ZStack(alignment: .topLeading) {
                            ForEach(diagram.backgrounds.indices.reversed(), id: \.self) { diagram.backgrounds[$0](proxy) }
                            diagram.interaction.background(proxy, in: space)
                            ForEach(Array(diagram.data.edgeIDs.enumerated()), id: \.element) { index, _ in
                                let edge = diagram.placement.routes[index]
                                if let route = routes[index], let start = proxy.frame(of: vertices[edge.source]),
                                    let end = proxy.frame(of: vertices[edge.destination])
                                {
                                    edgeView(edge, descriptor: diagram.data.edges[index], from: start, to: end, route: route, label: placements?[index])
                                        .transition(diagram.edgeTransition)
                                }
                            }
                        }
                        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
                        .modifier(DiagramObserver(proxy: proxy, reader: state))
                    }
                }
                .overlayPreferenceValue(Bounds.self) { anchors in
                    if !diagram.overlays.isEmpty || diagram.interaction.hasOverlay {
                        GeometryReader { geometry in
                            let proxy = resolve(anchors, in: geometry).0
                            ForEach(diagram.overlays.indices, id: \.self) { diagram.overlays[$0](proxy) }
                            diagram.interaction.overlay(proxy, in: space, edgeIDs: diagram.data.edgeIDs)
                        }
                    }
                }
                .transformPreference(Bounds.self) { $0 = [:] }
                .modifier(diagram.interaction.dragContext())
                .coordinateSpace(name: space)
                .environment(\.diagramReader, nil)
            }

            private func terminals(at index: Int) -> EdgeTerminals {
                EdgeTerminals(
                    blend: activeRoute,
                    ports: diagram.ports?(diagram.data.edges[index]) ?? diagram.placement.ports,
                    arrow: diagram.data.isDirected ? arrow : ArrowSettings(shape: .none)
                )
            }

            private func resolve(_ anchors: Bounds.Value, in geometry: GeometryProxy) -> (Proxy, [EdgeRoute?]) {
                let vertices = diagram.data.vertices
                var frames: [Vertex: CGRect] = [:]
                for vertex in vertices {
                    if let anchor = anchors[.vertex(vertex)] { frames[vertex] = frame(anchor, in: geometry) }
                }
                let routes = diagram.placement.routes.enumerated().map { index, edge -> EdgeRoute? in
                    guard let source = frames[vertices[edge.source]], let destination = frames[vertices[edge.destination]] else { return nil }
                    return EdgeRoute(
                        source: source,
                        destination: destination,
                        lane: edge.lane,
                        isLoop: edge.source == edge.destination,
                        bypass: edge.bypass,
                        axis: diagram.placement.axis,
                        routing: activeRoute.routing,
                        outline: diagram.outline?(vertices[edge.source]) ?? AnyShape(vertexStyle.vertexShape),
                        destinationOutline: diagram.outline?(vertices[edge.destination]),
                        terminals: terminals(at: index)
                    )
                }
                let proxy = Proxy(
                    vertices: vertices,
                    edges: diagram.data.edges,
                    bounds: CGRect(origin: .zero, size: geometry.size),
                    frames: frames,
                    paths: routes.map { $0?.path },
                    camera: activeCamera
                )
                return (proxy, routes)
            }

            // Anchors resolve from the left. Paths and the proxy use the leading edge.
            private func frame(_ anchor: Anchor<CGRect>, in proxy: GeometryProxy) -> CGRect {
                var frame = proxy[anchor]
                if direction == .rightToLeft { frame.origin.x = proxy.size.width - frame.maxX }
                return frame
            }

            @ViewBuilder
            private func vertexView(_ vertex: Vertex, degree: Int) -> some View {
                let selected = diagram.interaction.isSelected(vertex)
                let highlight = diagram.highlights.vertex(vertex)
                let configuration = GraphDiagramVertexConfiguration(
                    label: diagram.vertex(vertex),
                    isSelected: selected,
                    degree: degree,
                    tint: highlight ?? diagram.vertexColor?(vertex) ?? diagram.highlights.componentTint(for: vertex)
                )
                diagram.interaction.vertex(vertex) { vertexStyle.makeVertex(configuration: configuration) }
                    .opacity(diagram.highlights.opacity(for: highlight))
            }

            private func edgeView(
                _ edge: GraphDiagramConnection,
                descriptor: Edge,
                from source: CGRect,
                to destination: CGRect,
                route: EdgeRoute,
                label: EdgeLabelPlacement?
            ) -> some View {
                let resolvedRouting = activeRoute.routing
                let vertices = diagram.data.vertices
                let highlight = diagram.highlights.edge(descriptor)
                let configuration = GraphDiagramEdgeConfiguration(
                    label: diagram.edge(descriptor),
                    hasLabel: diagram.hasEdgeLabel,
                    source: source,
                    destination: destination,
                    path: route.path,
                    shaft: diagram.data.isDirected ? route.shaft : route.path,
                    arrowhead: diagram.data.isDirected && arrow.shape != .none && arrow.size > 0 ? route.arrowhead : nil,
                    isDirected: diagram.data.isDirected,
                    midpoint: diagram.data.isDirected ? route.shaftMidpoint : route.midpoint,
                    pathMidpoint: route.midpoint,
                    placedLabel: label,
                    isSelected: diagram.interaction.isEdgeSelected(descriptor),
                    isIncidentToSelection: diagram.interaction.isSelected(vertices[edge.source]) || diagram.interaction.isSelected(vertices[edge.destination]),
                    tint: highlight ?? diagram.edgeColor?(descriptor)
                        ?? diagram.highlights.componentTint(from: vertices[edge.source], to: vertices[edge.destination]),
                    routing: resolvedRouting,
                    isLoop: edge.source == edge.destination,
                    parallelIndex: edge.parallelIndex,
                    parallelCount: edge.parallelCount
                )
                return diagram.interaction.edge(descriptor, path: route.path) { edgeStyle.makeEdge(configuration: configuration) }
                    .opacity(diagram.highlights.opacity(for: highlight))
            }
        }
    }

    private enum DiagramBounds<Vertex: Hashable>: PreferenceKey {
        enum Key: Hashable {
            case vertex(Vertex)
            case label(DiagramEdgeID<Vertex>)
            case annotation(Int)
        }

        static var defaultValue: [Key: Anchor<CGRect>] { [:] }

        static func reduce(value: inout [Key: Anchor<CGRect>], nextValue: () -> [Key: Anchor<CGRect>]) {
            value.merge(nextValue()) { _, new in new }
        }
    }
#endif
