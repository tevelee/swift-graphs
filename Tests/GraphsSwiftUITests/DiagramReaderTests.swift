#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    @MainActor
    struct DiagramReaderTests {
        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        private func diagram(_ camera: DiagramCamera? = nil, edges: [String] = ["A", "A"]) -> GraphDiagramProxy<Int, String> {
            GraphDiagramProxy(
                vertices: [1, 2],
                edges: edges,
                bounds: CGRect(x: 0, y: 0, width: 100, height: 60),
                frames: [1: CGRect(x: 10, y: 10, width: 20, height: 20), 2: CGRect(x: 20, y: 20, width: 100, height: 40)],
                paths: [Path(CGRect(x: 1, y: 3, width: 4, height: 5)), Path(CGRect(x: 7, y: 5, width: 4, height: 5))],
                camera: camera
            )
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func geometryDistinguishesOccurrencesAndUsesDrawingOrder() {
            let proxy = diagram()
            #expect(proxy.vertex(at: CGPoint(x: 24, y: 24)) == 2)
            #expect(proxy.vertex(at: .zero) == nil)
            let point = CGPoint(x: 85, y: 15)
            #expect(proxy.vertex(at: proxy.leading(point, direction: .rightToLeft)) == 1)
            #expect(proxy.vertex(at: proxy.leading(point, direction: .leftToRight)) == nil)
            #expect(proxy.frame(of: [1, 2, 9]) == CGRect(x: 10, y: 10, width: 110, height: 50))
            #expect(proxy.frame(of: [8, 9]) == nil)
            #expect(proxy.path(of: "A") == proxy.path(at: 0))
            #expect(proxy.path(at: 1)?.boundingRect.minX == 7)
            #expect(proxy.path(at: -1) == nil)
            #expect(proxy.path(at: 2) == nil)
            #expect(proxy.path(of: "B") == nil)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func zoomPreservesTheCenteredPointAndHonorsChangesToLimits() {
            let camera = DiagramCamera()
            camera.configure(size: CGSize(width: 100, height: 100), zoom: 0.5 ... 3)
            let proxy = diagram(camera)
            proxy.focus(on: 1, scale: 2)
            #expect(camera.offset == CGSize(width: 60, height: 20))
            proxy.zoom(by: 2)
            #expect(camera.scale == 3)
            #expect(camera.offset == CGSize(width: 90, height: 30))
            camera.configure(size: .zero, zoom: 0.5 ... 1)
            #expect(camera.offset == CGSize(width: 30, height: 10))
            proxy.zoom(by: 0.1)
            #expect(camera.scale == 0.5)
            #expect(camera.offset == CGSize(width: 15, height: 5))
            proxy.center(on: CGPoint(x: 70, y: 30))
            #expect(camera.offset == CGSize(width: -10, height: 0))
            proxy.resetViewport()
            #expect(camera.scale == 1)
            #expect(camera.offset == .zero)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func viewportScalesAPanFromTheLeadingEdge() {
            let camera = DiagramCamera()
            camera.pan(by: CGSize(width: 10, height: -8))
            camera.zoom(by: 2)
            for direction in [LayoutDirection.leftToRight, .rightToLeft] {
                let frame = Measurement()
                let marker = Color.red.frame(width: 40, height: 20).background {
                    GeometryReader { proxy in
                        frame.value = proxy.frame(in: .named("viewport"))
                        return Color.clear
                    }
                }
                let view = DiagramViewport(camera: camera, zoom: nil, pan: true, content: marker)
                    .frame(width: 200, height: 100)
                    .coordinateSpace(name: "viewport")
                    .environment(\.layoutDirection, direction)
                _ = ImageRenderer(content: view).cgImage
                #expect(frame.value == CGRect(x: direction == .leftToRight ? 80 : 40, y: 14, width: 80, height: 40))
            }
        }

        @MainActor
        private final class Measurement {
            var value: CGRect?
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func fitIncludesVerticesOutsideTheLayoutAndRespectsPadding() {
            let camera = DiagramCamera()
            let proxy = diagram(camera)
            proxy.zoomToFit()
            #expect(camera.scale == 1)
            camera.configure(size: CGSize(width: 260, height: 140), zoom: nil)
            proxy.zoomToFit(padding: 10)
            #expect(camera.scale == 2)
            #expect(camera.offset == CGSize(width: -20, height: 0))
            proxy.focus(on: 999, scale: 9)
            proxy.zoom(by: .nan)
            proxy.center(on: CGPoint(x: CGFloat.infinity, y: 0))
            #expect(camera.scale == 2)
            #expect(camera.offset == CGSize(width: -20, height: 0))
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @Test func observerDetectsChangesToEdgesEvenWhenGeometryIsUnchanged() {
            let reader = DiagramReaderState<Int, String>()
            let original = DiagramObserver(proxy: diagram(), reader: reader)
            let same = DiagramObserver(proxy: diagram(), reader: reader)
            let renamed = DiagramObserver(proxy: diagram(edges: ["B", "A"]), reader: reader)
            #expect(original.snapshot == same.snapshot)
            #expect(original.snapshot != renamed.snapshot)
        }
    }
#endif
