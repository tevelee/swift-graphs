/// A unified query API for the per-vertex result of a single-source shortest-path computation.
///
/// Conforming types (e.g. ``Dijkstra/Result``, ``UniformCostSearch/Result``, ``AStar/Result``)
/// expose the same surface for reading distances and reconstructing paths, so call sites can
/// swap algorithms without changing how they consume the result.
public protocol ShortestPathResult<Vertex, Edge, Weight> {
    /// The vertex descriptor type.
    associatedtype Vertex
    /// The edge descriptor type.
    associatedtype Edge
    /// The weight type used for distances.
    associatedtype Weight

    /// The source vertex from which shortest paths were computed.
    var source: Vertex { get }

    /// The distance from ``source`` to `vertex`, or ``Cost/infinite`` if unreached.
    func distance(of vertex: Vertex) -> Cost<Weight>

    /// The edge by which `vertex` was reached on its shortest path, or `nil` if it has no
    /// predecessor (either it is the source or it has not been reached).
    func predecessorEdge(of vertex: Vertex) -> Edge?

    /// Whether a finite-distance path from ``source`` to `vertex` has been found.
    func hasPath(to vertex: Vertex) -> Bool
}

extension ShortestPathResult {
    /// Returns the distance to a vertex, using the same label as saved shortest paths.
    @inlinable
    public func distance(to vertex: Vertex) -> Cost<Weight> {
        distance(of: vertex)
    }

    /// Whether the destination has a finite distance in this result.
    @inlinable
    public func hasPath(to vertex: Vertex) -> Bool {
        if case .finite = distance(of: vertex) { return true }
        return false
    }

    /// The predecessor vertex of `vertex` along its shortest path, or `nil` if none.
    @inlinable
    public func predecessor<G: IncidenceGraph>(
        of vertex: Vertex,
        in graph: G
    ) -> Vertex? where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        predecessorEdge(of: vertex).flatMap(graph.source)
    }

    /// The sequence of vertex/edge pairs from ``source`` to `destination` (excluding ``source``).
    @inlinable
    public func path<G: IncidenceGraph>(
        to destination: Vertex,
        in graph: G
    ) -> [(vertex: Vertex, edge: Edge)] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        var result: [(Vertex, Edge)] = []
        walkPredecessors(from: destination, in: graph) { result.append(($0, $1)) }
        result.reverse()
        return result
    }

    /// All vertices on the shortest path from ``source`` to `destination`, in order.
    @inlinable
    public func vertices<G: IncidenceGraph>(
        to destination: Vertex,
        in graph: G
    ) -> [Vertex] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        var result: [Vertex] = []
        walkPredecessors(from: destination, in: graph) { vertex, _ in result.append(vertex) }
        result.append(source)
        result.reverse()
        return result
    }

    /// All edges on the shortest path from ``source`` to `destination`, in order.
    @inlinable
    public func edges<G: IncidenceGraph>(
        to destination: Vertex,
        in graph: G
    ) -> [Edge] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        var result: [Edge] = []
        walkPredecessors(from: destination, in: graph) { _, edge in result.append(edge) }
        result.reverse()
        return result
    }

    /// Builds both public path collections in a single walk of the predecessor chain.
    @inlinable
    internal func reconstructedPath<G: IncidenceGraph>(
        to destination: Vertex,
        in graph: G
    ) -> Path<Vertex, Edge> where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        var vertices: [Vertex] = []
        var edges: [Edge] = []
        walkPredecessors(from: destination, in: graph) { vertex, edge in
            vertices.append(vertex)
            edges.append(edge)
        }
        vertices.append(source)
        vertices.reverse()
        edges.reverse()
        return Path(source: source, destination: destination, vertices: vertices, edges: edges)
    }

    @inlinable
    internal func walkPredecessors<G: IncidenceGraph>(
        from destination: Vertex,
        in graph: G,
        visit: (Vertex, Edge) -> Void
    ) where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        var current = destination
        while let edge = predecessorEdge(of: current) {
            visit(current, edge)
            guard let previous = graph.source(of: edge) else { break }
            current = previous
        }
    }
}
