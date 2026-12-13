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
    /// Both an unreachable destination and the source itself produce an empty array.
    /// Use `shortestPath(to:in:)` to distinguish them and validate the predecessor chain.
    @inlinable
    public func path<G: IncidenceGraph>(
        to destination: Vertex,
        in graph: G
    ) -> [(vertex: Vertex, edge: Edge)] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        graph.predecessorPath(to: destination, predecessor: predecessorEdge(of:)) { ($0, $1) }
    }

    /// All vertices on the shortest path from ``source`` to `destination`, in order.
    /// This legacy query starts with the source even for an unreached destination.
    /// Use `shortestPath(to:in:)` when the destination may be unreachable.
    @inlinable
    public func vertices<G: IncidenceGraph>(
        to destination: Vertex,
        in graph: G
    ) -> [Vertex] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        graph.predecessorPath(to: destination, including: source, predecessor: predecessorEdge(of:)) { vertex, _ in vertex }
    }

    /// All edges on the shortest path from ``source`` to `destination`, in order.
    /// Both an unreachable destination and the source itself produce an empty array.
    @inlinable
    public func edges<G: IncidenceGraph>(
        to destination: Vertex,
        in graph: G
    ) -> [Edge] where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        graph.predecessorPath(to: destination, predecessor: predecessorEdge(of:)) { _, edge in edge }
    }
}

extension IncidenceGraph {
    /// Projects a predecessor chain directly into the requested representation.
    /// Vertex queries include the source even when the chain is empty.
    @inlinable
    func predecessorPath<Element>(
        to destination: VertexDescriptor,
        including source: Element? = nil,
        predecessor: (VertexDescriptor) -> EdgeDescriptor?,
        transform: (VertexDescriptor, EdgeDescriptor) -> Element
    ) -> [Element] {
        var result: [Element] = []
        var current = destination
        while let edge = predecessor(current) {
            result.append(transform(current, edge))
            guard let previous = self.source(of: edge) else { break }
            current = previous
        }
        if let source { result.append(source) }
        result.reverse()
        return result
    }
}

extension ShortestPathResult where Vertex: Hashable {
    /// Returns the path recorded by this visit, or nil if no finite distance or valid predecessor chain is available.
    /// Distances to vertices the search has yet to settle can still improve.
    @inlinable
    public func shortestPath(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Path<Vertex, Edge>? {
        guard hasPath(to: destination) else { return nil }
        return Path(from: source, to: destination, in: graph, predecessor: predecessorEdge(of:))
    }
}

extension Path where Vertex: Hashable {
    /// A finite row bounds the number of steps. For a visit supplied by a client, detect repeated vertices directly.
    @inlinable
    init?(
        from source: Vertex,
        to destination: Vertex,
        in graph: some IncidenceGraph<Vertex, Edge>,
        limit: Int? = nil,
        predecessor: (Vertex) -> Edge?
    ) {
        var current = destination
        var vertices = [destination]
        var edges: [Edge] = []
        var visited = Set<Vertex>()
        while current != source {
            if let limit {
                guard edges.count < limit else { return nil }
            } else {
                guard visited.insert(current).inserted else { return nil }
            }
            guard let edge = predecessor(current), graph.destination(of: edge) == current, let previous = graph.source(of: edge) else { return nil }
            edges.append(edge)
            vertices.append(previous)
            current = previous
        }
        vertices.reverse()
        edges.reverse()
        self.init(source: source, destination: destination, vertices: vertices, edges: edges)
    }
}
