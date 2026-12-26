import Graphs
import GraphsSwiftUI
import SwiftUI
import Testing

@MainActor
@Test func movingAVertexMovesBothAdjacentEdges() throws {
    let graph = InlineGraph(edges: [("Brief", "Design"), ("Design", "Review")])
    for translation in [CGSize.zero, CGSize(width: 0, height: -42), CGSize(width: -15, height: 68)] {
        var geometry: GraphDiagramProxy<String, SimpleEdge<String>>?
        let diagram = GraphDiagram(graph, layout: .layered(spacing: 100))
            .vertexOffsets(.constant(["Design": translation]))
            .graphOverlay { proxy in
                geometry = proxy
                return EmptyView()
            }
            .graphEdgeRouting(.curved)
            .padding(100)
        _ = try #require(ImageRenderer(content: diagram).nsImage)
        let proxy = try #require(geometry)
        let frame = try #require(proxy.frame(of: "Design"))
        let source = try #require(proxy.frame(of: "Brief"))
        #expect(abs(frame.midY - source.midY - translation.height) < 1)
        let incoming = try #require(proxy.path(at: 0)?.currentPoint)
        let outgoing = try #require(proxy.path(at: 1))
        var start: CGPoint?
        outgoing.forEach { if case .move(let point) = $0 { start = point } }
        let departure = try #require(start)
        #expect(abs(incoming.x - frame.minX) < 1)
        #expect(abs(departure.x - frame.maxX) < 1)
        #expect(abs(incoming.y - frame.midY) < 1)
        #expect(abs(departure.y - frame.midY) < 1)
    }
}
