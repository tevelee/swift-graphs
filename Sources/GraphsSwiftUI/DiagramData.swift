#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    struct DiagramData<Vertex: Hashable, Edge> {
        let vertices: [Vertex]
        let edges: [Edge]
        let connections: [DiagramConnection]
        let degrees: [Int]
        let isDirected: Bool

        init<G: VertexListGraph & EdgeListGraph & IncidenceGraph>(_ graph: G)
        where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
            isDirected = (graph as? any UndirectedIncidenceGraph)?.exposesBothIncidences != true
            vertices = Array(graph.vertices())
            let indices = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($1, $0) })
            var degrees = Array(repeating: 0, count: vertices.count)
            var counts: [ClosedRange<Int>: Int] = [:]
            let listed = graph.edges().compactMap { edge -> (Edge, Int, Int, Int)? in
                guard let source = graph.source(of: edge).flatMap({ indices[$0] }),
                    let destination = graph.destination(of: edge).flatMap({ indices[$0] })
                else { return nil }
                degrees[source] += 1
                degrees[destination] += 1
                let pair = min(source, destination) ... max(source, destination)
                let index = counts[pair, default: 0]
                counts[pair] = index + 1
                return (edge, source, destination, index)
            }
            self.degrees = degrees
            edges = listed.map(\.0)
            connections = listed.map { _, source, destination, index in
                // Orient the same lane consistently even when an edge runs in reverse.
                let count = counts[min(source, destination) ... max(source, destination), default: 1]
                let offset = CGFloat(index) - CGFloat(count - 1) / 2
                let lane = source == destination ? CGFloat(index) : (source < destination ? offset : -offset)
                return DiagramConnection(source: source, destination: destination, lane: lane, parallelIndex: index, parallelCount: count)
            }
        }

        func placement(_ layout: GraphDiagramLayout<Vertex>) -> DiagramPlacement {
            layout.prepare(vertices, connections, isDirected)
        }
    }

    struct DiagramConnection: Sendable {
        let source: Int
        let destination: Int
        let lane: CGFloat
        let parallelIndex: Int
        let parallelCount: Int
        var bypass: Axis?

        func route(from start: CGRect, to end: CGRect) -> EdgeRoute {
            EdgeRoute(source: start, destination: end, lane: lane, isLoop: source == destination, bypass: bypass)
        }
    }

    struct DiagramPlacement: Sendable {
        let routes: [DiagramConnection]
        var axis: Axis?
        var routing: GraphEdgeRouting?
        let positions: @Sendable ([CGSize]) -> [CGPoint]

        func frames(sizes: [CGSize]) -> [CGRect] {
            let centers = positions(sizes)
            return zip(centers, sizes).map { point, size in
                CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height)
            }
        }
    }
#endif
