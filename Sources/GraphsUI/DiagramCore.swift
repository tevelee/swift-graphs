#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// The vertices and edges of a diagram, without anything that a diagram style puts around them.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct DiagramCore<Graph, VertexLabel: View, EdgeLabel: View>: View
    where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
        let diagram: GraphDiagram<Graph, VertexLabel, EdgeLabel>

        @State private var planner = DiagramPlanner()
        @Environment(\.graphStyles) private var styles
        @Environment(\.layoutDirection) private var layoutDirection

        var body: some View {
            let content = DiagramContent(diagram, style: styles.vertex, isRightToLeft: layoutDirection == .rightToLeft)
            DiagramLayout(input: content.input, planner: planner) {
                ForEach(content.vertices) { vertex in
                    // Several views in one label stay together.
                    ZStack { vertex.style.apply(to: vertex.configuration) }
                        .environment(\.layoutDirection, layoutDirection)
                        // A label can contain a diagram of its own. SwiftUI does not say which of two reports comes first, so drop the inner one.
                        .transformPreference(DiagramGeometryKey.self) { $0 = .init() }
                        .background(
                            GeometryReader { proxy in
                                Color.clear.preference(key: LabelSizes.self, value: [vertex.index: proxy.size])
                            }
                        )
                        .transition(diagram.vertexTransition)
                }
            }
            .backgroundPreferenceValue(LabelSizes.self) { sizes in
                let input = input(content, sizes: sizes)
                Color.clear.preference(key: DiagramGeometryKey.self, value: .init(geometry: geometry(content, input)))
                if !styles.showsEdgesInFront { edges(content, input) }
            }
            .overlayPreferenceValue(LabelSizes.self) { sizes in
                if styles.showsEdgesInFront { edges(content, input(content, sizes: sizes)) }
            }
            .transformPreference(LabelSizes.self) { $0 = [:] }
            .transformAnchorPreference(key: DiagramGeometryKey.self, value: .bounds) { $0.frame = $1 }
            // Positions count from the left in every language.
            .environment(\.layoutDirection, .leftToRight)
        }

        @MainActor
        private func edges(_ content: DiagramContent<Graph>, _ input: DiagramInput?) -> some View {
            let lines = input.map { planner.plan(for: $0).lines } ?? []
            return ZStack {
                ForEach(content.edges) { edge in
                    if edge.index < lines.count {
                        ZStack { style(of: edge).apply(to: configuration(of: edge, line: lines[edge.index], isDirected: content.isDirected)) }
                            .environment(\.layoutDirection, layoutDirection)
                            .transition(diagram.edgeTransition)
                    }
                }
            }
        }

        @MainActor
        private func style(of edge: DiagramContent<Graph>.Edge) -> any GraphEdgeStyle {
            diagram.edgeStyle?(edge.descriptor) ?? styles.edge ?? LineGraphEdgeStyle.line
        }

        @MainActor
        private func configuration(of edge: DiagramContent<Graph>.Edge, line: DiagramPlan.Line, isDirected: Bool) -> GraphEdgeStyleConfiguration {
            let isLoop = edge.id.source == edge.id.destination
            return GraphEdgeStyleConfiguration(
                line: GraphLine(points: line.points, heading: line.heading, isLoop: isLoop, arrowhead: isDirected ? .open() : nil),
                label: diagram.edgeLabel.map { .init(content: AnyView($0(edge.descriptor))) },
                source: AnyHashable(edge.id.source),
                destination: AnyHashable(edge.id.destination),
                isDirected: isDirected,
                isReversed: line.isReversed,
                isLoop: isLoop
            )
        }

        /// The sizes arrive after the first layout, and for a moment they can belong to the previous graph.
        @MainActor
        private func input(_ content: DiagramContent<Graph>, sizes: [Int: CGSize]) -> DiagramInput? {
            var input = content.input
            input.sizes = content.vertices.indices.compactMap { sizes[$0] }
            return input.sizes.count == content.vertices.count ? input : nil
        }

        @MainActor
        private func geometry(_ content: DiagramContent<Graph>, _ input: DiagramInput?) -> DiagramGeometry? {
            guard let input else { return nil }
            let (plan, numbers) = (planner.plan(for: input), content.numbers)
            return DiagramGeometry(size: plan.size, centers: plan.centers, sizes: input.sizes, layers: plan.layers) {
                ($0.base as? Graph.VertexDescriptor).flatMap { numbers[$0] }
            }
        }
    }

    /// A graph with numbers in place of its vertices, and an identity for every line.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    @MainActor
    private struct DiagramContent<Graph>
    where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
        struct Vertex: Identifiable {
            let id: Graph.VertexDescriptor
            let index: Int
            let style: any GraphVertexStyle
            let configuration: GraphVertexStyleConfiguration
        }

        struct Edge: Identifiable {
            /// Descriptors can be equal, or change when an edge before them is removed. These follow an edge through an animation.
            struct ID: Hashable {
                let source, destination: Graph.VertexDescriptor
                var occurrence = 0
            }

            let id: ID
            let index: Int
            let descriptor: Graph.EdgeDescriptor
        }

        private(set) var vertices: [Vertex] = []
        private(set) var edges: [Edge] = []
        private(set) var numbers: [Graph.VertexDescriptor: Int] = [:]
        private(set) var input: DiagramInput
        let isDirected: Bool

        init(_ diagram: GraphDiagram<Graph, some View, some View>, style: (any GraphVertexStyle)?, isRightToLeft: Bool) {
            let graph = diagram.graph
            isDirected = !((graph as? any UndirectedIncidenceGraph)?.exposesBothIncidences ?? false)
            var names: [Graph.VertexDescriptor] = []
            for vertex in graph.vertices() where numbers[vertex] == nil {
                numbers[vertex] = names.count
                names.append(vertex)
            }
            var links: [DiagramInput.Link] = []
            var occurrences: [Edge.ID: Int] = [:]
            for edge in graph.edges() {
                guard let source = graph.source(of: edge), let destination = graph.destination(of: edge),
                    let start = numbers[source], let end = numbers[destination]
                else { continue }
                var id = Edge.ID(source: source, destination: destination)
                let occurrence = occurrences[id, default: 0]
                occurrences[id] = occurrence + 1
                id.occurrence = occurrence
                edges.append(Edge(id: id, index: links.count, descriptor: edge))
                links.append(.init(source: start, destination: end))
            }

            input = DiagramInput(placement: diagram.arrangement.placement(of: names, isRightToLeft: isRightToLeft), links: links)
            if let offset = diagram.offset {
                let offsets = names.map(offset)
                if offsets.contains(where: { $0 != .zero }) { input.offsets = offsets }
            }
            var (incoming, outgoing) = ([Int](repeating: 0, count: names.count), [Int](repeating: 0, count: names.count))
            for link in links {
                outgoing[link.source] += 1
                incoming[link.destination] += 1
            }
            for (index, vertex) in names.enumerated() {
                let style = diagram.vertexStyle?(vertex) ?? style ?? BorderedGraphVertexStyle<RoundedRectangle>.bordered
                let configuration = GraphVertexStyleConfiguration(
                    label: .init(content: AnyView(diagram.vertexLabel(vertex))),
                    vertex: AnyHashable(vertex),
                    incomingCount: incoming[index],
                    outgoingCount: outgoing[index]
                )
                vertices.append(Vertex(id: vertex, index: index, style: style, configuration: configuration))
                input.outlines.append(style.outline(configuration: configuration))
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphArrangement {
        fileprivate func placement(of vertices: [Vertex], isRightToLeft: Bool) -> DiagramInput.Placement {
            switch kind {
                case .layered(let options, let edge):
                    let direction: DiagramInput.Direction
                    switch edge {
                        case .bottom: direction = .down
                        case .top: direction = .up
                        case .trailing: direction = isRightToLeft ? .left : .right
                        case .leading: direction = isRightToLeft ? .right : .left
                    }
                    return .layered(options, direction)
                case .circular(let spacing): return .circular(spacing: spacing)
                case .fixed(let position): return .fixed(vertices.map(position))
                case .custom(let custom): return .custom(custom(vertices))
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct DiagramLayout: Layout {
        let input: DiagramInput
        let planner: DiagramPlanner

        private func plan(_ subviews: Subviews) -> DiagramPlan {
            var input = input
            input.sizes = subviews.map { $0.sizeThatFits(.unspecified) }
            return planner.plan(for: input)
        }

        func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
            plan(subviews).size
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) {
            for (subview, center) in zip(subviews, plan(subviews).centers) {
                subview.place(at: CGPoint(x: bounds.minX + center.x, y: bounds.minY + center.y), anchor: .center, proposal: .unspecified)
            }
        }
    }

    private struct LabelSizes: PreferenceKey {
        static var defaultValue: [Int: CGSize] { [:] }

        static func reduce(value: inout [Int: CGSize], nextValue: () -> [Int: CGSize]) {
            value.merge(nextValue()) { $1 }
        }
    }
#endif
