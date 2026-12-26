#if os(macOS)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct DragFrameTests {
        // Snapping must work with reference vertices that are not Sendable.
        private final class Vertex: Hashable {
            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        @available(macOS 13, *)
        private struct Measurements: View {
            @Environment(\.graphDragFrames) var frames
            let measured: [Vertex: CGRect]
            let record: ([Vertex: CGRect]) -> Void

            var body: some View {
                Color.clear
                    .preference(key: VertexFrames<Vertex>.self, value: measured)
                    .observeDiagramValue(frames as? [Vertex: CGRect] ?? [:], perform: record)
            }
        }

        @available(macOS 13, *)
        @Test func snappingReplacesFramesWhenTheLayoutChanges() {
            let a = Vertex()
            let b = Vertex()
            let editor = GraphDiagram(InlineGraph(edges: [(a, b)]))
                .vertexOffsets(.constant([:]))
                .snapToGrid()
                .vertexAlignmentGuides()
            var received: [Vertex: CGRect] = [:]
            func content(_ frames: [Vertex: CGRect]) -> some View {
                Measurements(measured: frames) { received = $0 }
                    .modifier(editor.interaction.dragContext())
            }

            let first = CGRect(x: 4, y: 8, width: 10, height: 15)
            let second = first.offsetBy(dx: 50, dy: 80)
            let host = NSHostingView(rootView: content([a: first]))
            host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
            for frames in [[a: first], [a: second, b: first], [b: second], [:]] {
                host.rootView = content(frames)
                // Publish the preference, then lay out the updated environment.
                host.layoutSubtreeIfNeeded()
                host.layoutSubtreeIfNeeded()
                #expect(received == frames)
            }
        }
    }
#endif
