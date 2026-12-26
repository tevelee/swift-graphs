#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct GraphHighlightTests {
        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func aPathHighlightsOnlyItsOwnParallelEdge() throws {
            var graph = KeyedGraph<String, NoValue, String>()
            let local = graph.addEdge(from: "Pier", to: "Town", value: "Local")
            let express = graph.addEdge(from: "Pier", to: "Town", value: "Express")
            let path = try #require(GraphPath(from: "Pier", edges: [express], in: graph))
            let base = GraphDiagram(graph).highlight(path, tint: .blue)
            let diagram = base.highlight(vertices: ["Town"], tint: .red).highlight(edges: [local], tint: .orange)
            #expect(base.highlights.edge(local) == nil)
            #expect(base.highlights.edge(express) == .blue)
            #expect(base.highlights.vertex("Town") == .blue)
            #expect(diagram.highlights.vertex("Pier") == .blue)
            #expect(diagram.highlights.vertex("Town") == .red)
            #expect(diagram.highlights.edge(express) == .blue)
            #expect(diagram.highlights.edge(local) == .orange)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func dimmingWaitsForANonemptyHighlight() {
            let graph = InlineGraph(edges: [(0, 1)])
            let base = GraphDiagram(graph).dimUnhighlighted().highlight(nil).highlight(vertices: []).highlight(edges: [])
            #expect(base.highlights.opacity(for: nil) == 1)
            let path = GraphPath(from: 0, edges: [], in: graph)
            let diagram = base.highlight(path)
            #expect(diagram.highlights.vertex(0) == .accentColor)
            #expect(diagram.highlights.opacity(for: diagram.highlights.vertex(0)) == 1)
            #expect(diagram.highlights.opacity(for: diagram.highlights.vertex(1)) == 0.25)
            #expect(diagram.dimUnhighlighted(-1).highlights.opacity(for: nil) == 0)
            #expect(diagram.dimUnhighlighted(2).highlights.opacity(for: nil) == 1)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func componentColorsRespectMembershipEvenWhenThePaletteRepeats() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (3, 4)])
            let partition = VertexPartition(groups: [[0, 1], [2], [3]])
            let base = GraphDiagram(graph).colorByComponent(partition, palette: [.teal, .orange]).dimUnhighlighted()
            #expect(base.highlights.componentTint(for: 0) == .teal)
            #expect(base.highlights.componentTint(for: 2) == .orange)
            #expect(base.highlights.componentTint(for: 3) == .teal)
            #expect(base.highlights.componentTint(for: 4) == nil)
            #expect(base.highlights.componentTint(from: 0, to: 1) == .teal)
            #expect(base.highlights.componentTint(from: 0, to: 3) == nil)
            #expect(base.highlights.componentTint(from: 4, to: 4) == nil)
            #expect(base.highlights.opacity(for: nil) == 1)
            #expect(base.colorByComponent(partition, palette: []).highlights.componentTint(for: 1) == nil)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func colorMapsReceiveVisibleDescriptorsAndHighlightsTakePriority() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let vertices = [0: Color.blue, 1: .purple].propertyMap
            let edges = graph.edgeMap { _ in Color.green }
            let first = SimpleEdge(source: 0, destination: 1)
            let second = SimpleEdge(source: 1, destination: 2)
            let style = ColorRecorder()
            let diagram = GraphDiagram(graph)
                .highlight(vertices: [1], tint: .red)
                .highlight(edges: [second], tint: .orange)
                .vertexTint(vertices)
                .edgeTint(edges)
                .graphDiagramStyle(style)
            _ = ImageRenderer(content: diagram).cgImage
            #expect(style.vertices == [.blue, .red, nil])
            #expect(style.edges == [.orange, .green])

            let other = ColorRecorder()
            let sparse = [first: Color.cyan].propertyMap
            let all = graph.vertexMap { _ in Color.indigo }
            let swapped = GraphDiagram(graph).vertexTint(all).edgeTint(sparse).graphDiagramStyle(other)
            _ = ImageRenderer(content: swapped).cgImage
            #expect(other.vertices == [.indigo])
            #expect(other.edges == [.cyan, nil])
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        private final class ColorRecorder: GraphDiagramStyle {
            var vertices: Set<Color?> = []
            var edges: Set<Color?> = []

            func makeVertex(configuration: VertexConfiguration) -> some View {
                vertices.insert(configuration.tint)
                return configuration.label
            }

            func makeEdge(configuration: EdgeConfiguration) -> some View {
                edges.insert(configuration.tint)
                return configuration.path.stroke()
            }
        }
    }
#endif
