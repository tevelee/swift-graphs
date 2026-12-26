#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct GraphTransitionTests {
        @Test func parallelDescriptorsAndEqualOccurrencesSurviveReordering() {
            struct Service: EdgeProtocol, Hashable {
                let source = "A"
                let destination = "B"
                let train: Int
            }
            let local = Service(train: 12)
            let express = Service(train: 15)
            let before = DiagramData(InlineGraph(edges: [local, local, express]))
            let after = DiagramData(InlineGraph(vertices: ["Z", "B", "A"], edges: [express, local, Service(train: 20), local]))
            #expect(Set(after.edgeIDs).count == 4)
            #expect(before.edgeIDs == [after.edgeIDs[1], after.edgeIDs[3], after.edgeIDs[0]])
        }

        @Test func unhashableEdgeDescriptorsKeepDirectedOccurrencesSeparate() {
            struct Connection: EdgeProtocol {
                let source: Int
                let destination: Int
            }
            let forward = Connection(source: 1, destination: 2)
            let reverse = Connection(source: 2, destination: 1)
            let first = DiagramData(InlineGraph(edges: [forward, forward]))
            let second = DiagramData(InlineGraph(vertices: [2, 1], edges: [reverse, forward, forward]))
            #expect(Set(second.edgeIDs).count == 3)
            #expect(first.edgeIDs == Array(second.edgeIDs.dropFirst()))
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func drawingClampsOvershootAndKeepsTheOriginalPathAtRest() {
            let path = Path { line in
                line.move(to: .zero)
                line.addLine(to: CGPoint(x: 100, y: 0))
            }
            let start = DiagramEdgeProgress(-0.2)
            let middle = DiagramEdgeProgress(0.5)
            let end = DiagramEdgeProgress(1.2)
            #expect(start.trim(path).isEmpty)
            #expect(start.labelOpacity == 0)
            #expect(middle.trim(path).boundingRect.width == 50)
            #expect(middle.arrowOpacity == 0)
            #expect(end.trim(path) == path)
            #expect(end.arrowOpacity == 1)
            #expect(end.labelOpacity == 1)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @MainActor
        @Test func strokeAppearsProgressivelyWithoutResizingTheLayout() throws {
            let graph = InlineGraph(edges: [(1, 2)])
            let diagram = GraphDiagram(graph, layout: .layered(spacing: 100)) { _ in
                Color.clear.frame(width: 40, height: 20)
            }
            .graphVertexTransition(.scale.combined(with: .opacity))
            .graphEdgeTransition(.draw)
            .graphDiagramStyle(.plain)
            .environment(\.colorScheme, .light)

            var coverage: [Int] = []
            for fraction: CGFloat in [0, 0.25, 0.5, 0.75, 1] {
                let frame = diagram.modifier(DiagramEdgeDrawing(animatableData: fraction))
                let image = try #require(ImageRenderer(content: frame).cgImage)
                #expect(image.width == 180)
                #expect(image.height == 20)
                coverage.append(try paintedPixels(image))
            }
            #expect(coverage.first == 0)
            #expect(zip(coverage, coverage.dropFirst()).allSatisfy { $0 < $1 })
        }

        // Compare coverage instead of exact pixels. Rasterization can vary by OS.
        private func paintedPixels(_ image: CGImage) throws -> Int {
            let width = image.width
            let height = image.height
            let rect = CGRect(x: 0, y: 0, width: width, height: height)
            var pixels = [UInt8](repeating: 255, count: width * height)
            try pixels.withUnsafeMutableBytes { raw in
                let context = try #require(
                    CGContext(
                        data: raw.baseAddress,
                        width: width,
                        height: height,
                        bitsPerComponent: 8,
                        bytesPerRow: width,
                        space: CGColorSpaceCreateDeviceGray(),
                        bitmapInfo: CGImageAlphaInfo.none.rawValue
                    )
                )
                context.draw(image, in: rect)
            }
            return pixels.count { $0 < 255 }
        }
    }
#endif
