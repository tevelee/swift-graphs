#if canImport(SwiftUI)
    import Graphs
    import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct GraphAnnotationTests {
        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func annotationsFollowTheMeasuredVertexInBothDirections() {
            for direction in [LayoutDirection.leftToRight, .rightToLeft] {
                let frames = Frames()
                let graph = InlineGraph(edges: [(1, 2)])
                let view = GraphDiagram(graph, layout: .layered(spacing: 40)) { _ in
                    Color.clear.frame(width: 40, height: 24)
                }
                .graphAnnotation(at: 1) { frames.mark("top") }
                .graphAnnotation(at: 1, position: .bottom, spacing: 10) { frames.mark("bottom") }
                .graphAnnotation(at: 1, position: .leading) { frames.mark("leading") }
                .graphAnnotation(at: 1, position: .trailing) { frames.mark("trailing") }
                .graphAnnotation(at: 3) { frames.mark("missing") }
                .graphDiagramStyle(.plain)
                .coordinateSpace(name: "diagram")
                .padding(40)
                .environment(\.layoutDirection, direction)
                _ = ImageRenderer(content: view).cgImage
                let mirrored = direction == .rightToLeft
                let center: CGFloat = mirrored ? 100 : 20
                #expect(frames.values["top"] == CGRect(x: center - 8, y: -14, width: 16, height: 8))
                #expect(frames.values["bottom"] == CGRect(x: center - 8, y: 34, width: 16, height: 8))
                #expect(frames.values["leading"] == CGRect(x: mirrored ? 126 : -22, y: 8, width: 16, height: 8))
                #expect(frames.values["trailing"] == CGRect(x: mirrored ? 58 : 46, y: 8, width: 16, height: 8))
                #expect(frames.values["missing"] == nil)
            }
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func clustersWrapTheirVisibleMembersAndCanNest() {
            let frames = Frames()
            let graph = InlineGraph(edges: [(1, 2), (2, 3)])
            let phase = graph.vertexMap { $0 == 3 ? "send" : "prepare" }
            let view = GraphDiagram(graph, layout: .layered(spacing: 40)) { _ in
                Color.clear.frame(width: 40, height: 24)
            }
            .graphClusters(by: { phase[$0] }, padding: 8, frames.region)
            .graphCluster([1, 3, 5]) { frames.region("all") }
            .graphCluster([5]) { frames.region("missing") }
            .graphCluster([]) { frames.region("empty") }
            .graphDiagramStyle(.plain)
            .coordinateSpace(name: "diagram")
            .padding(24)
            _ = ImageRenderer(content: view).cgImage
            #expect(frames.values["prepare"] == CGRect(x: -8, y: -8, width: 136, height: 40))
            #expect(frames.values["send"] == CGRect(x: 152, y: -8, width: 56, height: 40))
            #expect(frames.values["all"] == CGRect(x: -12, y: -12, width: 224, height: 48))
            #expect(frames.values["empty"] == nil)
            #expect(frames.values["missing"] == nil)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func partitionClustersSkipUnassignedVerticesWhenTheClosureIgnoresItsIndex() {
            let frames = Frames()
            let graph = InlineGraph(edges: [(1, 2)])
            let partition = VertexPartition<Int>(groups: [])
            let view = GraphDiagram(graph, layout: .layered(spacing: 40))
                .graphClusters(by: partition) { _ in frames.region("partition") }
                .graphClusters(by: graph.vertexMap { partition[$0] }) { _ in frames.region("map") }
                .coordinateSpace(name: "diagram")
                .padding(24)
            _ = ImageRenderer(content: view).cgImage
            #expect(frames.values["partition"] == nil)
            #expect(frames.values["map"] != nil)
        }

        @MainActor
        private final class Frames {
            var values: [String: CGRect] = [:]

            func mark(_ name: String) -> some View {
                region(name).frame(width: 16, height: 8)
            }

            func region(_ name: String) -> some View {
                GeometryReader { proxy in
                    self.values[name] = proxy.frame(in: .named("diagram"))
                    return Color.red
                }
            }
        }
    }
#endif
