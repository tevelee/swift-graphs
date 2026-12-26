#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct GraphInteractionTests {
        @MainActor
        private final class Value<T> {
            var value: T

            init(_ value: T) { self.value = value }

            var binding: Binding<T> {
                Binding(get: { self.value }, set: { self.value = $0 })
            }
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func actionsObserveTheUpdatedSelection() {
            let graph = InlineGraph(edges: [("A", "B")])
            let single = Value<String?>(nil)
            let multiple = Value<Set<String>>(["B"])
            var taps: [String] = []
            let diagram = GraphDiagram(graph, selection: single.binding)
                .onVertexTap { _ in taps.append(single.value ?? "none") }
            let many = diagram.vertexSelection(multiple.binding)
                .onVertexTap { _ in taps.append(multiple.value.sorted().joined()) }
            diagram.interaction.tapVertex("A")
            #expect(diagram.interaction.isSelected("A"))
            many.interaction.tapVertex("A")
            #expect(many.interaction.isSelected("B"))
            many.interaction.tapVertex("A")
            #expect(!many.interaction.isSelected("A"))
            #expect(single.value == "A")
            diagram.interaction.tapVertex("A")
            #expect(single.value == nil)
            #expect(taps == ["A", "AB", "B", "none"])
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func edgeSelectionUsesDescriptorEqualityAndLeavesVerticesAlone() {
            let graph = InlineGraph(edges: [(1, 2), (1, 2), (2, 1)])
            let edges = Array(graph.edges())
            let selection = Value<SimpleEdge<Int>?>(nil)
            let vertex = Value<Int?>(1)
            var visited: [SimpleEdge<Int>] = []
            let interaction = GraphDiagram(graph, selection: vertex.binding)
                .edgeSelection(selection.binding)
                .onEdgeTap { visited.append($0) }
                .interaction
            interaction.tapEdge(edges[0])
            #expect(interaction.isEdgeSelected(edges[1]))
            #expect(!interaction.isEdgeSelected(edges[2]))
            interaction.tapEdge(edges[1])
            #expect(selection.value == nil)
            #expect(vertex.value == 1)
            #expect(visited == Array(edges.prefix(2)))
        }

        #if !os(tvOS)
            @available(macOS 13, iOS 16, watchOS 9, *)
            @Test func dragAccumulatesOffsetsAndHonorsPins() {
                let offsets = Value([1: CGSize(width: 4, height: 7)])
                let interaction = GraphDiagram(InlineGraph(edges: [(1, 2)]))
                    .vertexOffsets(offsets.binding, pinned: [2])
                    .onVertexDrag { _, _ in
                    } onEnded: { _, _ in
                    }
                    .interaction
                let delta = CGSize(width: -3, height: 8)
                interaction.move(1, by: delta)
                interaction.move(1, by: delta)
                interaction.move(2, by: delta)
                #expect(offsets.value == [1: CGSize(width: -2, height: 23)])
            }

            @available(macOS 13, iOS 16, watchOS 9, *)
            @Test func selectedEdgesFollowOffsetsWhileTheLayoutStaysPut() {
                let graph = InlineGraph(edges: [(1, 2)])
                let edge = SimpleEdge(source: 1, destination: 2)
                let observations = Value<GraphDiagramEdgeConfiguration?>(nil)
                let view = GraphDiagram(graph, layout: .layered(spacing: 60)) { _ in
                    Color.clear.frame(width: 40, height: 24)
                }
                .vertexOffsets(.constant([1: CGSize(width: 12, height: 8)]))
                .edgeSelection(.constant(edge))
                .graphDiagramStyle(InspectEdge(observations: observations))
                _ = ImageRenderer(content: view).cgImage
                #expect(observations.value?.source == CGRect(x: 12, y: 8, width: 40, height: 24))
                #expect(observations.value?.destination == CGRect(x: 100, y: 0, width: 40, height: 24))
                #expect(observations.value?.isSelected == true)
                #expect(observations.value?.isIncidentToSelection == false)
            }

            @available(macOS 13, iOS 16, watchOS 9, *)
            private struct InspectEdge: GraphDiagramStyle {
                let observations: Value<GraphDiagramEdgeConfiguration?>

                func makeVertex(configuration: VertexConfiguration) -> some View {
                    configuration.label
                }

                func makeEdge(configuration: EdgeConfiguration) -> some View {
                    observations.value = configuration
                    return configuration.path.stroke()
                }
            }

            @available(macOS 13, iOS 16, watchOS 9, *)
            @Test func marqueeReplacesSelectionAndAcceptsReverseDrags() {
                let selection = Value<Set<Int>>([1])
                let interaction = GraphDiagram(InlineGraph(edges: [(1, 2), (2, 3)]))
                    .vertexSelection(selection.binding, marquee: true)
                    .interaction
                let rect = CGRect(x: 80, y: 40, width: -40, height: -30)
                interaction.select(in: rect, vertices: [1, 2, 3]) {
                    CGRect(x: CGFloat($0) * 24, y: 4, width: 10, height: 10)
                }
                #expect(selection.value == [2, 3])
                interaction.select(in: rect, vertices: [1]) { _ in nil }
                #expect(selection.value.isEmpty)
            }

            @available(macOS 13, iOS 16, watchOS 9, *)
            @Test func connectionRequiresADistinctDestination() {
                var pairs: [[Int]] = []
                let diagram = GraphDiagram(InlineGraph(edges: [(1, 2)]))
                let editor = diagram.onConnectVertices { pairs.append([$0, $1]) }.interaction
                #expect(!diagram.interaction.hasOverlay)
                #expect(editor.hasOverlay)
                editor.connect(2, to: nil)
                editor.connect(2, to: 2)
                editor.connect(2, to: 1)
                #expect(pairs == [[2, 1]])
            }
        #endif

        #if os(macOS) || os(iOS) || os(visionOS)
            @available(macOS 13, iOS 16, *)
            @Test func menusAndHoverComposeWithoutChangingSelection() {
                let selection = Value<Int?>(1)
                var hovered: [Int] = []
                let diagram = GraphDiagram(InlineGraph(edges: [(1, 2)]), selection: selection.binding)
                    .vertexContextMenu { Text("Vertex \($0)") }
                    .edgeContextMenu { Text("From \($0.source)") }
                    .onVertexHover { vertex, inside in if inside { hovered.append(vertex) } }
                    .onEdgeHover { edge, inside in if inside { hovered.append(edge.destination) } }
                diagram.interaction.vertices.hover?(1, true)
                diagram.interaction.edges.hover?(SimpleEdge(source: 1, destination: 2), true)
                #expect(hovered == [1, 2])
                #expect(selection.value == 1)
                #expect(diagram.interaction.vertices.menu?(1) != nil)
                #expect(diagram.interaction.edges.menu?(SimpleEdge(source: 1, destination: 2)) != nil)
            }
        #endif
    }
#endif
