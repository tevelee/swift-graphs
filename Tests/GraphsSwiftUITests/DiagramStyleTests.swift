#if canImport(SwiftUI)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct DiagramStyleTests {
        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func stylesReceiveTheRightAppearanceForEveryOccurrence() {
            let graph = InlineGraph(vertices: ["Offline"], edges: [("A", "B"), ("A", "B"), ("B", "A"), ("B", "B")])
            let observations = Observations()
            let diagram = GraphDiagram(graph, selection: .constant("B"), edge: { Text($0.source) })
                .vertexTint { $0 == "A" ? .green : nil }
                .edgeTint { $0.source == $0.destination ? .orange : nil }
                .graphDiagramStyle(InspectStyle(observations: observations))
            // Exercise the SwiftUI hierarchy on headless macOS runners as well.
            ImageRenderer(content: diagram).render { size, draw in
                if let context = CGContext(
                    data: nil,
                    width: Int(ceil(size.width)),
                    height: Int(ceil(size.height)),
                    bitsPerComponent: 8,
                    bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) {
                    draw(context)
                }
            }
            #expect(observations.vertices == ["0-normal-inherit", "3-normal-green", "5-selected-inherit"])
            #expect(observations.edges == ["0/3", "1/3", "2/3", "loop"])
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        private final class Observations {
            var vertices: Set<String> = []
            var edges: Set<String> = []
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        private struct InspectStyle: GraphDiagramStyle {
            let observations: Observations

            func makeVertex(configuration: VertexConfiguration) -> some View {
                let state = configuration.isSelected ? "selected" : "normal"
                let color = configuration.tint == .green ? "green" : "inherit"
                observations.vertices.insert("\(configuration.degree)-\(state)-\(color)")
                return configuration.label
            }

            func makeEdge(configuration: EdgeConfiguration) -> some View {
                if configuration.isIncidentToSelection && configuration.isDirected {
                    if configuration.isLoop && configuration.tint == .orange {
                        observations.edges.insert("loop")
                    } else if configuration.tint == nil {
                        observations.edges.insert("\(configuration.parallelIndex)/\(configuration.parallelCount)")
                    }
                }
                return configuration.path.stroke()
            }
        }
    }
#endif
