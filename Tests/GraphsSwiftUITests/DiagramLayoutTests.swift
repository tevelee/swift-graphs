#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct DiagramLayoutTests {
        @Test func automaticTracesUndirectedPathsFromTheFirstEndpoint() {
            let graph = InlineGraph(vertices: [2, 0, 3, 1], edges: [(0, 1), (2, 1), (2, 3)])
            let data = DiagramData(graph.indexingIncomingEdges().undirected())
            let positions = data.placement(.automatic).positions(Array(repeating: CGSize(width: 56, height: 24), count: 4))
            let order = positions.indices.sorted { positions[$0].x < positions[$1].x }
            #expect(order.map { data.vertices[$0] } == [0, 1, 2, 3])
            #expect(Set(positions.map(\.y)).count == 1)
            #expect(data.placement(.automatic).routes.allSatisfy { $0.bypass == nil })
        }

        @Test func automaticFollowsTheCycleInsteadOfInsertionOrder() {
            let ring = InlineGraph(vertices: [0, 1, 2, 3], edges: [(0, 2), (2, 1), (1, 3), (3, 0)])
            let positions = DiagramData(ring).placement(.automatic).positions(Array(repeating: CGSize(width: 20, height: 20), count: 4))
            #expect(positions[0].y < 0 && positions[1].y > 0)
            #expect(positions[2].x > 0 && positions[3].x < 0)
            let disconnected = InlineGraph(edges: [(0, 1), (1, 0), (2, 3), (3, 2)])
            #expect(DiagramData(disconnected).placement(.automatic).axis == .horizontal)
        }

        @Test func automaticRecognizesAHubAndPreservesOrdinaryLayers() {
            let star = InlineGraph(edges: (1 ... 6).map { ($0, 0) })
            let data = DiagramData(star)
            let sizes = (0 ... 6).map { CGSize(width: 30 + $0 * 20, height: 40) }
            let frames = data.placement(.automatic).frames(sizes: sizes)
            #expect(frames == data.placement(.circular(center: 0)).frames(sizes: sizes))
            #expect(frames[1].midX == 0 && frames[1].midY == 0)
            for (index, frame) in frames.enumerated() {
                #expect(!frames.prefix(index).contains { $0.intersects(frame) })
            }
            #expect(data.placement(.circular(center: -1)).frames(sizes: sizes) == data.placement(.circular()).frames(sizes: sizes))
            #expect(DiagramData(InlineGraph(edges: [(0, 1), (1, 2)])).placement(.automatic).axis == .horizontal)
        }

        @Test func undirectedCycleCanUseDifferentStoredDirections() {
            let loop = InlineGraph(edges: [(0, 1), (2, 1), (2, 3), (0, 3)])
            #expect(DiagramData(loop).placement(.automatic).axis == .horizontal)
            let data = DiagramData(loop.indexingIncomingEdges().undirected())
            let sizes = Array(repeating: CGSize(width: 50, height: 20), count: 4)
            #expect(data.placement(.automatic).positions(sizes) == data.placement(.circular()).positions(sizes))
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @MainActor
        @Test func changingTheLayoutRepositionsUnchangedLabels() {
            let graph = InlineGraph(edges: [("A", "B")])
            func diagram(_ axis: Axis) -> some View {
                GraphDiagram(graph, layout: .layered(axis: axis)) { _ in
                    Color.clear.frame(width: 30, height: 20)
                }.graphDiagramStyle(.plain)
            }
            let renderer = ImageRenderer(content: diagram(.horizontal))
            renderer.render { size, _ in #expect(size == CGSize(width: 124, height: 20)) }
            renderer.content = diagram(.vertical)
            renderer.render { size, _ in #expect(size == CGSize(width: 30, height: 104)) }
        }

        @Test func gridMeasuresEachColumnAndRow() {
            let data = DiagramData(InlineGraph<Int, SimpleEdge<Int>>(vertices: 0 ..< 7, edges: []))
            let sizes = (0 ..< 7).map { CGSize(width: 24 + $0 * 10, height: 24 + $0) }
            let frames = data.placement(.grid(columns: 3, spacing: 10)).frames(sizes: sizes)
            #expect(frames[0].midX == frames[6].midX)
            #expect(frames[6].maxX + 10 <= frames[4].minX)
            #expect(frames[2].maxY + 10 <= frames[5].minY)
            #expect(data.placement(.automatic).frames(sizes: sizes) == data.placement(.grid(columns: 3)).frames(sizes: sizes))
            let empty = DiagramData(InlineGraph<Int, SimpleEdge<Int>>())
            for layout in [GraphDiagramLayout<Int>.automatic, .grid(columns: 0), .circular(center: 1)] {
                #expect(empty.placement(layout).frames(sizes: []).isEmpty)
            }
        }

        @Test func customReceivesStyledSizesAndAllEdges() {
            let data = DiagramData(InlineGraph(vertices: ["C"], edges: [("A", "B"), ("A", "B")]))
            let layout = GraphDiagramLayout<String>.custom { vertices, edges in
                vertices.map { item in
                    let count = edges.filter { $0.source == item.vertex }.count
                    return CGPoint(x: item.size.width, y: CGFloat(count))
                }
            }
            let frames = data.placement(layout).frames(sizes: Array(repeating: CGSize(width: 20, height: 10), count: 3))
            #expect(frames.map(\.midY) == [0, 2, 0])
            #expect(frames.allSatisfy { $0.midX == 20 })
        }
    }
#endif
