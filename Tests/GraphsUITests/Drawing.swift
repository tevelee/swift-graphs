#if canImport(SwiftUI)
    import Graphs
    import GraphsUI
    import SwiftUI
    import Testing

    /// Draws edges with a closure.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct TestEdgeStyle<Content: View>: GraphEdgeStyle {
        @ViewBuilder let content: (Configuration) -> Content

        func makeBody(configuration: Configuration) -> some View { content(configuration) }
    }

    /// The lines that a diagram draws, and the frames of its labels.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    @MainActor
    final class Drawing {
        private(set) var edges: [GraphEdgeStyleConfiguration] = []
        private(set) var frames: [String: CGRect] = [:]
        private(set) var picture: Picture?

        /// Draws labels as blue boxes, 40 by 20 points unless a size is given, and edges as black lines.
        init<Graph>(
            _ graph: Graph,
            _ arrangement: GraphArrangement<Graph.VertexDescriptor> = .layered(),
            sizes: [String: CGSize] = [:],
            direction: LayoutDirection = .leftToRight,
            configure: (GraphDiagram<Graph, AnyView, EmptyView>) -> GraphDiagram<Graph, AnyView, EmptyView> = { $0 }
        ) throws where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
            let diagram = GraphDiagram(graph, arrangement: arrangement) { vertex in
                let size = sizes["\(vertex)"] ?? CGSize(width: 40, height: 20)
                AnyView(Picture.Paint.blue.color.frame(width: size.width, height: size.height))
            }
            picture = try Picture(
                of: configure(diagram)
                    .graphVertexStyle(.plain)
                    .graphEdgeStyle(TestEdgeStyle { self.add($0).line.stroke(Picture.Paint.black.color, style: StrokeStyle(lineWidth: 2, lineJoin: .round)) })
                    .graphOverlay { self.add($0, Array(graph.vertices())) }
                    .environment(\.layoutDirection, direction)
            )
        }

        /// Draws edges between names.
        convenience init(
            _ edges: [(String, String)],
            _ arrangement: GraphArrangement<String> = .layered(),
            sizes: [String: CGSize] = [:],
            direction: LayoutDirection = .leftToRight,
            configure: (GraphDiagram<InlineGraph<String, SimpleEdge<String>>, AnyView, EmptyView>) -> GraphDiagram<
                InlineGraph<String, SimpleEdge<String>>, AnyView, EmptyView
            > = { $0 }
        ) throws {
            let graph = InlineGraph(edges: edges.map { (source: $0.0, destination: $0.1) })
            try self.init(graph, arrangement, sizes: sizes, direction: direction, configure: configure)
        }

        private func add(_ configuration: GraphEdgeStyleConfiguration) -> GraphEdgeStyleConfiguration {
            edges.append(configuration)
            return configuration
        }

        private func add(_ proxy: GraphProxy, _ vertices: [some Hashable]) -> Color {
            for vertex in vertices { frames["\(vertex)"] = proxy.frame(of: vertex) }
            return .clear
        }

        func edge(_ source: some Hashable, _ destination: some Hashable) -> GraphEdgeStyleConfiguration? {
            edges.last { $0.source == AnyHashable(source) && $0.destination == AnyHashable(destination) }
        }

        func line(_ source: some Hashable, _ destination: some Hashable) -> GraphLine? { edge(source, destination)?.line }

        /// The line of the only edge.
        var line: GraphLine? { edges.last?.line }
    }
#endif
