#if canImport(SwiftUI)
    import Graphs
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct DiagramTests {
        @Test func preservesRepeatedEdgesAndIsolatedVertices() {
            let graph = InlineGraph(vertices: ["Park", "Mill", "Port"], edges: [("Mill", "Port"), ("Port", "Mill"), ("Mill", "Port"), ("Port", "Port")])
            let diagram = DiagramData(graph)
            #expect(diagram.vertices == ["Park", "Mill", "Port"])
            #expect(diagram.edges.count == 4)
            #expect(diagram.connections.map(\.lane) == [-1, 0, -1, 0])
            #expect(diagram.isDirected)
            let trails = DiagramData(graph.indexingIncomingEdges().undirected())
            #expect(!trails.isDirected)
            #expect(trails.edges.count == 4)
        }

        @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
        @MainActor
        @Test func repeatedVerticesShareALayoutPositionButParallelEdgesStaySeparate() {
            final class Input: VertexListGraph, EdgeListGraph, IncidenceGraph {
                typealias VertexDescriptor = Int
                typealias EdgeDescriptor = SimpleEdge<Int>

                let links = [SimpleEdge(source: 0, destination: 1), SimpleEdge(source: 0, destination: 1), SimpleEdge(source: 1, destination: 1)]
                var vertexListings = 0
                var edgeListings = 0

                var vertexCount: Int { 3 }
                var edgeCount: Int { links.count }

                func vertices() -> AnyIterator<Int> {
                    vertexListings += 1
                    return AnyIterator([2, 0, 2, 1, 0].makeIterator())
                }

                func edges() -> AnyIterator<EdgeDescriptor> {
                    edgeListings += 1
                    return AnyIterator(links.makeIterator())
                }

                func source(of edge: EdgeDescriptor) -> Int? { edge.source }
                func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
                func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] { links.filter { $0.source == vertex } }
            }

            let graph = Input()
            let data = GraphDiagram(graph).data
            #expect(graph.vertexListings == 1)
            #expect(graph.edgeListings == 1)
            #expect(data.vertices == [2, 0, 1])
            #expect(data.edges == graph.links)
            #expect(Set(data.edgeIDs).count == 3)
            #expect(data.connections.map(\.source) == [1, 1, 2])
            #expect(data.connections.map(\.destination) == [2, 2, 2])
            #expect(data.degrees == [0, 2, 4])
        }

        @Test func layersUseAllPredecessorsAndMeasuredWidths() {
            let graph = InlineGraph(edges: [("Plan", "Ship"), ("Plan", "Build"), ("Build", "Ship"), ("Review", "Ship")])
            let diagram = DiagramData(graph)
            let sizes = [CGSize(width: 50, height: 20), CGSize(width: 20, height: 30), CGSize(width: 80, height: 10), CGSize(width: 70, height: 10)]
            let frames = diagram.placement(.layered(axis: .horizontal, spacing: 40)).frames(sizes: sizes)
            #expect(frames[0].maxX + 40 <= frames[2].minX)
            #expect(frames[2].maxX + 40 == frames[1].minX)
            #expect(frames[0].maxY < frames[3].minY)
        }

        @Test func routesFollowTheChosenShapeAndAxis() {
            let from = CGRect(x: 0, y: 0, width: 40, height: 40)
            let to = from.offsetBy(dx: 120, dy: 90)
            let diagonal = EdgeRoute(source: from, destination: to, lane: 0, isLoop: false, outline: Circle())
            #expect(abs(hypot(diagonal.start.x - 20, diagonal.start.y - 20) - 20) < 0.1)
            #expect(abs(hypot(diagonal.end.x - 140, diagonal.end.y - 110) - 20) < 0.1)
            for routing in [GraphEdgeRouting.orthogonal, .curved] {
                let route = EdgeRoute(source: from, destination: to, lane: 0, isLoop: false, axis: .vertical, routing: routing)
                #expect(route.start == CGPoint(x: 20, y: 40))
                #expect(route.end == CGPoint(x: 140, y: 90))
                #expect(route.midpoint == CGPoint(x: 80, y: 65))
                let back = EdgeRoute(source: to, destination: from, lane: 0, isLoop: false, axis: .horizontal, routing: routing)
                #expect(back.start.x == to.minX)
                #expect(back.end.x == from.maxX)
            }
        }

        @Test func longEdgesBypassInterveningLayers() {
            let graph = InlineGraph(edges: [(1, 2), (2, 3), (1, 3)])
            for axis in [Axis.horizontal, .vertical] {
                let arrangement = DiagramData(graph).placement(.layered(axis: axis))
                let sizes = Array(repeating: CGSize(width: 60, height: 32), count: 3)
                let frames = arrangement.frames(sizes: sizes)
                let detour = arrangement.routes[1].route(from: frames[0], to: frames[2])
                #expect(!frames[1].contains(detour.midpoint))
                #expect(axis == .horizontal ? detour.midpoint.y < frames[1].minY : detour.midpoint.x > frames[1].maxX)
            }
        }

        @Test func cyclesAndEmptyGraphsHaveFiniteLayouts() {
            let graph = InlineGraph(edges: [(1, 2), (2, 1), (2, 3), (3, 3)])
            let data = DiagramData(graph)
            let sizes = Array(repeating: CGSize(width: 56, height: 40), count: 3)
            for layout in [GraphDiagramLayout<Int>.layered(), .circular()] {
                let frames = data.placement(layout).frames(sizes: sizes)
                #expect(frames.count == 3)
                for (index, frame) in frames.enumerated() {
                    #expect(frame.minX.isFinite && frame.minY.isFinite)
                    #expect(!frames.prefix(index).contains { $0.intersects(frame) })
                }
                #expect(DiagramData(InlineGraph<Int, SimpleEdge<Int>>()).placement(layout).frames(sizes: []).isEmpty)
            }
        }

        @Test func arrowAndLabelStayOutsideWideDestination() {
            let from = CGRect(x: 0, y: 0, width: 40, height: 32)
            let to = CGRect(x: 104, y: 0, width: 200, height: 32)
            let route = EdgeRoute(source: from, destination: to, lane: 0, isLoop: false)
            #expect(route.end.x == to.minX)
            #expect(route.midpoint.x == 72)
            #expect(route.arrowhead.boundingRect.maxX == to.minX)
        }

        @Test func routesStopAtBoundariesAndSeparateParallelEdges() {
            let a = CGRect(x: 0, y: 0, width: 60, height: 32)
            let b = CGRect(x: 200, y: 0, width: 50, height: 32)
            let forward = EdgeRoute(source: a, destination: b, lane: 0, isLoop: false)
            #expect(forward.start == CGPoint(x: 60, y: 16))
            #expect(forward.end == CGPoint(x: 200, y: 16))
            let reverse = EdgeRoute(source: b, destination: a, lane: 0.5, isLoop: false)
            let other = EdgeRoute(source: a, destination: b, lane: 0.5, isLoop: false)
            #expect(reverse.midpoint.y < 16 && other.midpoint.y > 16)
            let loop = EdgeRoute(source: a, destination: a, lane: 0, isLoop: true)
            #expect(loop.midpoint.y < a.minY)
            #expect(loop.start != loop.end)
        }
    }
#endif
