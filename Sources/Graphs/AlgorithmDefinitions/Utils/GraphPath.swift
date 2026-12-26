/// A path in a graph represented as a sequence of vertices and edges.
///
/// A path connects a source vertex to a destination vertex through a sequence
/// of intermediate vertices and the edges that connect them.
public struct GraphPath<Vertex, Edge> {
    /// The starting vertex of the path.
    public let source: Vertex

    /// The ending vertex of the path.
    public let destination: Vertex

    /// The sequence of vertices in the path, including source and destination.
    public let vertices: [Vertex]

    /// The sequence of edges in the path.
    public let edges: [Edge]

    /// Creates a new path.
    ///
    /// - Precondition: The vertex sequence starts with `source`, ends with `destination`, and has one more entry than
    ///   the edge sequence. Each edge joins the corresponding consecutive vertices in traversal order.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The ending vertex
    ///   - vertices: The sequence of vertices in the path
    ///   - edges: The sequence of edges in the path
    @inlinable
    public init(source: Vertex, destination: Vertex, vertices: [Vertex], edges: [Edge]) {
        self.source = source
        self.destination = destination
        self.vertices = vertices
        self.edges = edges
    }
}

/// A path through a particular graph type, using that graph's vertex and edge descriptors.
///
/// Use it in a signature that names a concrete graph, a graph view or a generic parameter.
///
/// ```swift
/// typealias Roads = WeightedGraph<String, UInt>
///
/// func commute(in roads: Roads) -> PathIn<Roads>? {
///     roads.shortestPath(from: "Home", to: "Office", weight: .value)
/// }
/// ```
public typealias PathIn<G: Graph> = GraphPath<G.VertexDescriptor, G.EdgeDescriptor>

extension GraphPath: Sendable where Vertex: Sendable, Edge: Sendable {}

/// Two paths are equal when they visit the same vertices along the same edges. Routes over different parallel edges differ,
/// even though their vertices match. Compare ``vertices`` when the choice of edge does not matter.
extension GraphPath: Equatable where Vertex: Equatable, Edge: Equatable {}
extension GraphPath: Hashable where Vertex: Hashable, Edge: Hashable {}
