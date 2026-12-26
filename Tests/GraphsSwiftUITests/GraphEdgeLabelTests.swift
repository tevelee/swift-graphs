#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct GraphEdgeLabelTests {
        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func aCrossingRouteMovesBothLabelsWhileEachKeepsItsOwnLine() {
            let frame = CGRect(x: -10, y: -10, width: 20, height: 20)
            let frames = [
                frame.offsetBy(dx: -100, dy: 0), frame.offsetBy(dx: 100, dy: 0),
                frame.offsetBy(dx: 0, dy: -100), frame.offsetBy(dx: 0, dy: 100),
            ]
            let routes = [
                EdgeRoute(source: frames[0], destination: frames[1], lane: 0, isLoop: false),
                EdgeRoute(source: frames[2], destination: frames[3], lane: 0, isLoop: false),
            ]
            let plan = EdgeLabelPlan(
                positions: [.init(), .init()],
                terminals: [.init(), .init()],
                directed: false,
                outlines: frames.map { _ in AnyShape(Rectangle()) },
                routing: .direct
            )
            let labels = plan.resolve(routes, frames: frames, sizes: [CGSize(width: 40, height: 16), CGSize(width: 32, height: 16)])
            #expect(abs(labels[0].center.x) >= 25)
            #expect(abs(labels[1].center.y) >= 13)
            #expect(abs(labels[0].center.y) < 0.1)
            #expect(abs(labels[1].center.x) < 0.1)
            #expect(!labels[0].bounds.intersects(labels[1].bounds))
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func curvesDisplaceOnlyLabelsNearTheStroke() {
            let from = CGRect(x: -160, y: -10, width: 20, height: 20)
            let to = from.offsetBy(dx: 300, dy: 0)
            let arc = EdgeRoute(source: from, destination: to, lane: 2, isLoop: false)
            let segment = EdgeRoute(source: from, destination: to, lane: 0, isLoop: false)
            let size = CGSize(width: 24, height: 10)
            let plan = EdgeLabelPlan(
                positions: [.init(offset: .init(width: 0, height: arc.midpoint.y)), .init(0.8)],
                terminals: [.init(), .init()],
                directed: false,
                outlines: [],
                routing: .direct
            )
            let moved = plan.resolve([segment, arc], frames: [from, to], sizes: [size, size])
            #expect(!moved[0].bounds.contains(arc.midpoint))
            let unchanged = plan.resolve([segment], frames: [from, to], sizes: [size])
            #expect(unchanged[0].bounds.contains(arc.midpoint))
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func measuredVertexCaptionsAndCustomRegionsProtectTheirBounds() throws {
            let graph = InlineGraph(edges: [(0, 1)])
            let recorder = LabelRecorder()
            let diagram = GraphDiagram(graph, layout: .layered(spacing: 160)) { _ in
                Color.blue.frame(width: 20, height: 24)
            } edge: { _ in
                Color.red.frame(width: 32, height: 16)
            }
            .graphAnnotation(at: 0, position: .trailing, spacing: 8) { Text("Notice").frame(width: 94, height: 20) }
            .edgeLabelPosition()
            .edgeLabelObstacles { proxy in
                guard let frame = proxy.frame(of: 0) else { return [] }
                return [CGRect(x: frame.maxX, y: frame.midY - 44, width: 120, height: 34)]
            }
            .graphDiagramStyle(.plain)
            .graphEdgeStyle(recorder)
            let image = try #require(ImageRenderer(content: diagram).cgImage)
            let center = try #require(recorder.center)
            let start = try #require(recorder.endpoints.first)
            #expect(center.y >= start.midY + 23)
            #expect(center.y + 8 <= CGFloat(image.height))
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func fractionAndOffsetUseTheVisibleShaft() {
            let from = CGRect(x: 0, y: 0, width: 40, height: 24)
            let to = from.offsetBy(dx: 168, dy: 0)
            let edge = EdgeRoute(source: from, destination: to, lane: 0, isLoop: false)
            let position = GraphEdgeLabelPosition(0.25, offset: CGSize(width: 3, height: -8))
            let result = position.resolve(on: edge, directed: true, size: CGSize(width: 16, height: 10), avoiding: [from, to])
            #expect(abs(result.center.x - 73) < 0.5)
            #expect(result.center.y == 4)
            #expect(result.angle == .zero)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func reversedSlopesKeepTextUprightAndReserveItsRotatedFrame() {
            let from = CGRect(x: 0, y: 0, width: 40, height: 24)
            let to = from.offsetBy(dx: 168, dy: 168)
            let edge = EdgeRoute(source: to, destination: from, lane: 0, isLoop: false)
            let position = GraphEdgeLabelPosition(followsEdge: true)
            let result = position.resolve(on: edge, directed: false, size: CGSize(width: 36, height: 12), avoiding: [from, to])
            #expect(abs(result.angle.degrees - 45) < 0.2)
            #expect(abs(result.bounds.width - 48 / sqrt(2)) < 0.1)
            #expect(abs(result.bounds.height - result.bounds.width) < 0.1)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func labelsAvoidVerticesAndEarlierLabels() {
            let from = CGRect(x: 0, y: 0, width: 40, height: 24)
            let to = from.offsetBy(dx: 56, dy: 0)
            let edge = EdgeRoute(source: from, destination: to, lane: 0, isLoop: false)
            let label = GraphEdgeLabelPosition()
            let size = CGSize(width: 120, height: 30)
            let first = label.resolve(on: edge, directed: true, size: size, avoiding: [from, to])
            let second = label.resolve(on: edge, directed: true, size: size, avoiding: [from, to, first.bounds])
            for frame in [first.bounds, second.bounds] {
                #expect(!frame.intersects(from))
                #expect(!frame.intersects(to))
            }
            #expect(!first.bounds.intersects(second.bounds))
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func measuredLabelExpandsTheRenderedDiagram() throws {
            let graph = InlineGraph(edges: [(0, 1)])
            let recorder = LabelRecorder()
            let diagram = GraphDiagram(graph, layout: .layered(spacing: 20)) { _ in
                Color.blue.frame(width: 20, height: 20)
            } edge: { _ in
                Color.red.frame(width: 144, height: 24)
            }
            .edgeLabelPosition()
            .graphDiagramStyle(.plain)
            .graphEdgeStyle(recorder)
            let image = try #require(ImageRenderer(content: diagram).cgImage)
            #expect(image.width >= 144)
            #expect(image.height >= 44)
            let center = try #require(recorder.center)
            let frame = CGRect(x: center.x - 72, y: center.y - 12, width: 144, height: 24)
            #expect(frame.minX >= 0 && frame.maxX <= CGFloat(image.width))
            #expect(frame.minY >= 0 && frame.maxY <= CGFloat(image.height))
            #expect(!recorder.endpoints.contains { frame.intersects($0) })
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        private final class LabelRecorder: GraphEdgeStyle {
            var center: CGPoint?
            var endpoints: [CGRect] = []

            func makeEdge(configuration: EdgeConfiguration) -> some View {
                center = configuration.labelPosition
                endpoints = [configuration.source, configuration.destination]
                return configuration.stroke(.secondary)
            }
        }
    }
#endif
