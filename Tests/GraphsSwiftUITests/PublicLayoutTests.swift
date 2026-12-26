#if canImport(SwiftUI)
    import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct PublicLayoutTests {
        @Test func anExternalLayoutCanReuseTheLayerBuilder() {
            let layout = GraphDiagramLayout<String> { vertices, edges, _, options in
                let layers = GraphDiagramPlacement.layers(count: vertices.count, edges: edges)
                let groups = layers.map { options.ordered($0, in: vertices) }
                return .layered(groups, edges: edges, axis: .vertical, spacing: options.configuration.spacing ?? 0)
            }
            let edges = [GraphDiagramConnection(source: 0, destination: 1), .init(source: 0, destination: 2)]
            let plan = layout.ordered(by: <).spacing(34).reversed().prepare(["Start", "B", "A"], edges, true)
            let frames = plan.frames(sizes: Array(repeating: CGSize(width: 50, height: 20), count: 3))
            #expect(frames[0].minY == frames[1].maxY + 34)
            #expect(frames[2].maxX <= frames[1].minX)
        }

        @Test func ringOrientationAndGridGaps() {
            let sizes = Array(repeating: CGSize(width: 20, height: 10), count: 4)
            let ring = GraphDiagramLayout<Int>.circular().startAngle(.zero).radius(70).clockwise(false)
            let centers = ring.prepare([1, 2, 3, 4], [], false).positions(sizes)
            #expect(centers[0].x == 70 && centers[1].y == -70)
            let grid = GraphDiagramLayout<Int>.grid(columns: 2).spacing(horizontal: 20, vertical: 15)
            let boxes = grid.prepare([1, 2, 3, 4], [], false).frames(sizes: sizes)
            #expect(boxes[1].minX - boxes[0].maxX == 20)
            #expect(boxes[2].minY - boxes[0].maxY == 15)
        }

        @Test func crossingReductionUsesAllIncomingNeighbors() {
            let edges = [GraphDiagramConnection(source: 0, destination: 2), .init(source: 0, destination: 3), .init(source: 1, destination: 2)]
            let plan = GraphDiagramLayout<Int>.layered().minimizeCrossings().prepare([0, 1, 2, 3], edges, true)
            let centers = plan.positions(Array(repeating: CGSize(width: 20, height: 10), count: 4))
            #expect(centers[3].y < centers[2].y)
        }
    }
#endif
