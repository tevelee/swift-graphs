#if canImport(SwiftUI)
    import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct ClusteredLayoutTests {
        @Test func groupsUseMeasuredBoundsAndKeepVertexAndEdgeOrder() {
            let layout = GraphDiagramLayout<Int>.clustered(
                by: { $0 % 2 },
                outer: .layered(spacing: 32),
                layout: { key in
                    key == 0 ? .grid(columns: 1, spacing: 10) : .grid(columns: 2, spacing: 20)
                }
            )
            let edges = [(1, 3), (2, 1), (0, 2)].map { GraphDiagramConnection(source: $0.0, destination: $0.1) }
            let result = layout.prepare([0, 1, 2, 3], edges, true)
            #expect(result.routes.map(\.source) == [1, 2, 0])
            #expect(result.routes.map(\.destination) == [3, 1, 2])
            for width in [22, 80] {
                let sizes = [width, 12, 30, 40].map { CGSize(width: $0, height: 20) }
                let frames = result.frames(sizes: sizes)
                #expect(frames[0].maxY + 10 == frames[2].minY)
                #expect(frames[1].maxX + 20 == frames[3].minX)
                #expect(frames[0].union(frames[2]).maxX + 32 == frames[1].minX)
                #expect(frames[1].midY == frames[0].union(frames[2]).midY)
            }
        }

        @Test func layoutsReceiveOnlyTheirOwnEdgesIncludingLoopsAndRepeatedEdges() {
            let inside = GraphDiagramLayout<Int> { vertices, edges, directed, _ in
                #expect(!directed)
                if vertices == [0, 2] {
                    #expect(edges.map(\.source) == [0, 0, 1])
                    #expect(edges.map(\.destination) == [1, 1, 1])
                } else {
                    #expect(vertices == [1] && edges.isEmpty)
                }
                return GraphDiagramLayout<Int>.grid(columns: 1).prepare(vertices, edges, directed)
            }
            let outside = GraphDiagramLayout<Int> { vertices, edges, directed, _ in
                #expect(!directed && vertices == [0, 1])
                #expect(edges.map(\.source) == [1, 0])
                #expect(edges.map(\.destination) == [0, 1])
                return GraphDiagramLayout<Int>.layered(axis: .vertical).edgeRouting(.curved).prepare(vertices, edges, directed)
            }
            let layout = GraphDiagramLayout<Int>.clustered(by: { $0 % 2 }, outer: outside, layout: { _ in inside })
            let edges = [(0, 2), (1, 0), (0, 2), (2, 2), (2, 1)].map { GraphDiagramConnection(source: $0.0, destination: $0.1) }
            let result = layout.prepare([0, 1, 2], edges, false)
            #expect(result.axis == .vertical && result.routing == .curved)
            #expect(result.routes.count == edges.count)
        }

        @Test func nestedGroupsSupportIsolatesAndLocalCoordinatesFarFromTheOrigin() {
            let pairs = GraphDiagramLayout<Int>.clustered(
                by: { $0 / 2 },
                outer: .grid(columns: 1, spacing: 15),
                layout: { _ in
                    .positioned { CGPoint(x: 800 + $0 * 40, y: -70) }
                }
            )
            let blocks = GraphDiagramLayout<Int>.clustered(by: { $0 / 4 }, outer: .grid(columns: 2, spacing: 60), layout: { _ in pairs })
            #expect(blocks.prepare([], [], true).frames(sizes: []).isEmpty)
            let result = blocks.prepare(Array(0 ..< 5), [], true)
            let frames = result.frames(sizes: Array(repeating: CGSize(width: 20, height: 10), count: 5))
            #expect(frames[0].midX == frames[2].midX && frames[1].midX == frames[3].midX)
            #expect(frames[0].maxY + 15 == frames[2].minY)
            #expect(frames[1].maxX + 60 == frames[4].minX)
            #expect(frames[0].midX + 40 == frames[1].midX)
        }
    }
#endif
