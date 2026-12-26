#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    // Parallel edges can share a descriptor. Count only equal occurrences,
    // independently of the lane chosen for routing parallel and reciprocal edges.
    struct DiagramEdgeID<Vertex: Hashable>: Hashable {
        enum Key: Hashable {
            case descriptor(AnyHashable)
            case endpoints(Vertex, Vertex)
        }

        let key: Key
        let occurrence: Int
    }

    struct DiagramData<Vertex: Hashable, Edge> {
        let vertices: [Vertex]
        let edges: [Edge]
        let edgeIDs: [DiagramEdgeID<Vertex>]
        let connections: [GraphDiagramConnection]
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
            var occurrences: [DiagramEdgeID<Vertex>.Key: Int] = [:]
            edgeIDs = listed.map { [vertices] edge, source, destination, _ in
                let key: DiagramEdgeID<Vertex>.Key
                if let descriptor = edge as? AnyHashable {
                    key = .descriptor(descriptor)
                } else {
                    key = .endpoints(vertices[source], vertices[destination])
                }
                let occurrence = occurrences[key, default: 0]
                occurrences[key] = occurrence + 1
                return DiagramEdgeID(key: key, occurrence: occurrence)
            }
            connections = listed.map { _, source, destination, index in
                // Orient the same lane consistently even when an edge runs in reverse.
                let count = counts[min(source, destination) ... max(source, destination), default: 1]
                let offset = CGFloat(index) - CGFloat(count - 1) / 2
                let lane = source == destination ? CGFloat(index) : (source < destination ? offset : -offset)
                return GraphDiagramConnection(source: source, destination: destination, lane: lane, parallelIndex: index, parallelCount: count)
            }
        }

        func placement(_ layout: GraphDiagramLayout<Vertex>) -> GraphDiagramPlacement {
            layout.prepare(vertices, connections, isDirected)
        }
    }

    /// One edge occurrence with endpoints indexing the layout's vertex array.
    public struct GraphDiagramConnection: Sendable {
        /// Index of the source vertex.
        public let source: Int
        /// Index of the destination vertex.
        public let destination: Int
        /// Signed separation from the center line for parallel edges.
        public let lane: CGFloat
        /// Occurrence index among edges of this pair.
        public let parallelIndex: Int
        /// Occurrence count for this pair in either direction.
        public let parallelCount: Int
        /// Axis to bypass when this connection skips a layer.
        public var bypass: Axis?

        /// Creates a connection for the supplied vertex indices.
        public init(source: Int, destination: Int, lane: CGFloat = 0, parallelIndex: Int = 0, parallelCount: Int = 1) {
            self.source = source
            self.destination = destination
            self.lane = lane
            self.parallelIndex = parallelIndex
            self.parallelCount = parallelCount
        }

        func route(from start: CGRect, to end: CGRect) -> EdgeRoute {
            EdgeRoute(source: start, destination: end, lane: lane, isLoop: source == destination, bypass: bypass)
        }
    }

    /// A prepared layout. SwiftUI can measure it many times with different label sizes.
    public struct GraphDiagramPlacement: Sendable {
        /// Connections in their original order, with any routing adjustments.
        public let routes: [GraphDiagramConnection]
        /// The direction of progression between layers.
        public var axis: Axis?
        /// Preferred routing for the layout.
        public var routing: GraphEdgeRouting?
        /// Optional connection points for the prepared layout.
        public var ports: GraphEdgePorts?
        /// Returns centers in input order for the measured vertex sizes.
        public let positions: @Sendable ([CGSize]) -> [CGPoint]

        /// Supply the input connections in order and one finite center per vertex.
        public init(routes: [GraphDiagramConnection], axis: Axis? = nil, positions: @escaping @Sendable ([CGSize]) -> [CGPoint]) {
            self.routes = routes
            self.axis = axis
            self.positions = positions
        }

        /// Returns the rectangles occupied by the styled labels.
        public func frames(sizes: [CGSize]) -> [CGRect] {
            let centers = positions(sizes)
            precondition(centers.count == sizes.count && centers.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "Return one finite center per vertex.")
            return zip(centers, sizes).map { point, size in
                CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height)
            }
        }
    }
#endif
