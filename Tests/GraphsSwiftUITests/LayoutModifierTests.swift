#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct LayoutModifierTests {
        @Test func orderingAutomaticPathsAndCyclesChoosesAStartAndFollowsEdges() {
            let path = InlineGraph(edges: [(2, 1), (2, 0), (3, 0)])
            let sizes = Array(repeating: CGSize(width: 20, height: 20), count: 4)
            let data = DiagramData(path.indexingIncomingEdges().undirected())
            let layout = GraphDiagramLayout<Int>.automatic.ordered(by: >)
            let points = data.placement(layout).positions(sizes)
            let order = points.indices.sorted { points[$0].x < points[$1].x }
            #expect(order.map { data.vertices[$0] } == [3, 0, 2, 1])

            let ring = InlineGraph(vertices: 0 ... 3, edges: [(0, 1), (1, 2), (2, 3), (3, 0)])
            let directed = DiagramData(ring).placement(layout).positions(sizes)
            #expect(directed[3].y < 0 && directed[0].x > 0)
            let undirected = DiagramData(ring.indexingIncomingEdges().undirected()).placement(layout).positions(sizes)
            #expect(undirected[3].y < 0 && undirected[2].x > 0)
        }

        @Test func verticalLayersAlignRowsAndSortOnlySiblings() {
            let data = DiagramData(InlineGraph(edges: [("Start", "Z"), ("Start", "A"), ("Z", "End"), ("A", "End")]))
            let sizes = [CGSize(width: 50, height: 20), CGSize(width: 40, height: 15), CGSize(width: 60, height: 30), CGSize(width: 24, height: 40)]
            let base = GraphDiagramLayout<String>.layered(axis: .vertical, spacing: 9, siblingSpacing: 4)
            let layout = base.alignment(.bottomLeading).ordered(by: <).spacing(32).siblingSpacing(12).edgeRouting(.curved)
            let placement = data.placement(layout)
            let frames = placement.frames(sizes: sizes)
            #expect(placement.routing == .curved)
            #expect(frames[0].minX == frames[2].minX && frames[0].minX == frames[3].minX)
            #expect(frames[0].maxY + 32 == frames[2].minY)
            #expect(frames[2].maxX + 12 == frames[1].minX)
            #expect(frames[2].maxY == frames[1].maxY)
            #expect(frames[2].maxY + 32 == frames[3].minY)
            let original = data.placement(base).frames(sizes: sizes)
            #expect(original[1].maxX + 4 == original[2].minX)
            #expect(original[0].maxY + 9 == original[2].minY)
            #expect(original[0].midX == original[3].midX)
            #expect(data.placement(base).routing == nil)
        }

        @Test func horizontalLayersSupportFractionalAlignmentAndStableTies() {
            let data = DiagramData(InlineGraph(edges: [(7, 5), (7, 1), (7, 2)]))
            let sizes = Array(repeating: CGSize(width: 30, height: 10), count: 4)
            let layout = GraphDiagramLayout<Int>.automatic.ordered { $0 % 2 < $1 % 2 }
                .alignment(.bottom).alignment(UnitPoint(x: 0.5, y: 0.25)).siblingSpacing(5).spacing(17)
            let frames = data.placement(layout).frames(sizes: sizes)
            #expect(frames[0].maxX + 17 == frames[3].minX)
            #expect(frames[3].minY + 7.5 == frames[0].minY)
            #expect(frames[3].maxY + 5 == frames[1].minY)
            #expect(frames[1].maxY + 5 == frames[2].minY)
        }

        @Test func sortedGridAlignsUnequalLabelsInTheirOwnCells() {
            let graph = InlineGraph<Int, SimpleEdge<Int>>(vertices: [3, 1, 2], edges: [])
            let data = DiagramData(graph)
            let sizes = [CGSize(width: 40, height: 10), CGSize(width: 70, height: 20), CGSize(width: 30, height: 42)]
            let layout = GraphDiagramLayout<Int>.grid(columns: 2).spacing(18).ordered(by: <).alignment(.bottomTrailing).siblingSpacing(8)
            let frames = data.placement(layout).frames(sizes: sizes)
            #expect(frames[0].maxX == frames[1].maxX)
            #expect(frames[1].maxY == frames[2].maxY)
            #expect(frames[1].maxX + 8 == frames[2].minX)
            #expect(frames[1].maxY + 18 == frames[0].minY)
            #expect(data.placement(.automatic.ordered(by: <).alignment(.bottomTrailing).spacing(18).siblingSpacing(8)).frames(sizes: sizes) == frames)
        }

        @Test func customLayoutsReceiveOrderedSizesAndPreferences() {
            let data = DiagramData(InlineGraph(edges: [(7, 3), (3, 5)]))
            let sizes = data.vertices.map { CGSize(width: $0 * 10, height: 20) }
            let layout = GraphDiagramLayout<Int>.custom { vertices, edges, configuration in
                #expect(vertices.map(\.vertex) == [3, 5, 7])
                #expect(vertices.map(\.size.width) == [30, 50, 70])
                #expect(edges.map(\.source) == [7, 3])
                #expect(configuration.alignment == .trailing)
                #expect(configuration.spacing == 12 && configuration.siblingSpacing == 6)
                return vertices.indices.map { CGPoint(x: $0 * 100, y: 0) }
            }
            .alignment(.trailing).siblingSpacing(6).ordered(by: <).spacing(12)
            #expect(data.placement(layout).positions(sizes).map(\.x) == [200, 0, 100])
        }

        @Test func zeroGapsAndEmptyLayersAreValid() {
            let data = DiagramData(InlineGraph(edges: [(0, 1), (0, 2)]))
            let sizes = Array(repeating: CGSize(width: 30, height: 10), count: 3)
            let layout = GraphDiagramLayout<Int>.layered().spacing(-10).siblingSpacing(-3).alignment(.top)
            let frames = data.placement(layout).frames(sizes: sizes)
            #expect(frames[0].maxX == frames[1].minX)
            #expect(frames[1].maxY == frames[2].minY)
            let empty = DiagramData(InlineGraph<Int, SimpleEdge<Int>>())
            #expect(empty.placement(layout.ordered(by: <)).frames(sizes: []).isEmpty)
        }

        @Test func sortingKeepsRingCenterAndConnectionIdentity() {
            let data = DiagramData(InlineGraph(edges: [(4, 2), (4, 1), (4, 3)]))
            let sizes = Array(repeating: CGSize(width: 30, height: 40), count: 4)
            let placement = data.placement(.circular(center: 4).ordered(by: <).spacing(10))
            let points = placement.positions(sizes)
            #expect(points[0] == .zero)
            #expect(points[2] == CGPoint(x: 0, y: -60))
            #expect(points[1].x > 0 && points[3].x < 0)
            #expect(placement.routes.map(\.destination) == [1, 2, 3])
        }
    }
#endif
