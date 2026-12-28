/// A unified query API for the per-vertex result of a single-source shortest-path computation.
///
/// Conforming types (e.g. ``DijkstraVisits/Visit`` and ``AStarVisits/Visit``)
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

    /// The recorded distance from ``source`` to `vertex`, or ``Cost/infinite`` if unreached. A later visit may improve it.
    func distance(to vertex: Vertex) -> Cost<Weight>

    /// The edge by which `vertex` was reached on the recorded path, or `nil` if it has no
    /// predecessor (either it is the source or it has not been reached).
    func predecessorEdge(of vertex: Vertex) -> Edge?

    /// Whether a finite-distance path to `vertex` has been recorded, even if its distance can still improve.
    func hasPath(to vertex: Vertex) -> Bool
}

extension ShortestPathResult {
    /// Whether the destination has a finite distance in this result.
    @inlinable
    public func hasPath(to vertex: Vertex) -> Bool {
        if case .finite = distance(to: vertex) { return true }
        return false
    }

    /// The recorded predecessor vertex of `vertex`, or `nil` if none.
    @inlinable
    public func predecessor<G: IncidenceGraph>(
        of vertex: Vertex,
        in graph: G
    ) -> Vertex? where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        graph.predecessorSource(of: predecessorEdge(of: vertex))
    }

}

extension IncidenceGraph {
    // Brent's cycle check doubles the interval between checkpoints. Save one
    // vertex and compare before replacing it at steps 1, 2, 4, 8 and so on.
    @inline(__always) @inlinable
    func revisitsCheckpoint(
        _ vertex: VertexDescriptor,
        after steps: Int,
        checkpoint: inout VertexDescriptor,
        same: ((VertexDescriptor, VertexDescriptor) -> Bool)?
    ) -> Bool {
        if same?(vertex, checkpoint) == true { return true }
        if steps.nonzeroBitCount == 1 { checkpoint = vertex }
        return false
    }

    /// Project a predecessor chain without building an intermediate path.
    /// Discard the whole projection if a parent is missing or a read is interrupted.
    @inlinable
    func predecessorPath<Element>(
        from root: VertexDescriptor,
        to destination: VertexDescriptor,
        including source: Element? = nil,
        same: ((VertexDescriptor, VertexDescriptor) -> Bool)?,
        predecessor: (VertexDescriptor) -> EdgeDescriptor?,
        transform: (VertexDescriptor, EdgeDescriptor) -> Element
    ) -> [Element] {
        let cancellation = GraphCancellation(Self.self)
        var result: [Element] = []
        var current = destination
        var checkpoint = current
        while !cancellation.hasRunOut, let edge = predecessor(current) {
            guard let previous = predecessorSource(of: edge, endingAt: current, cancellation: cancellation, same: same) else { return [] }
            guard !revisitsCheckpoint(previous, after: result.count + 1, checkpoint: &checkpoint, same: same),
                !cancellation.hasRunOut
            else { return [] }
            result.append(transform(current, edge))
            current = previous
        }
        guard !cancellation.hasRunOut, same?(current, root) != false, !cancellation.hasRunOut else { return [] }
        if let source { result.append(source) }
        result.reverse()
        return result
    }
}

extension GraphPath {
    /// Collects the edges of a route while `vertices` walks it from the destination and passes each arrival to its argument.
    /// A route without any vertex was broken or interrupted.
    @inline(__always) @inlinable
    init?(vertices walk: ((Vertex, Edge) -> Vertex) -> [Vertex]) {
        var edges: [Edge] = []
        let vertices = walk { vertex, edge in
            edges.append(edge)
            return vertex
        }
        guard let source = vertices.first, let destination = vertices.last else { return nil }
        edges.reverse()
        self.init(source: source, destination: destination, vertices: vertices, edges: edges)
    }
}

extension ShortestPathResult where Vertex: Equatable {
    /// Returns the path recorded by this visit, or nil if no finite distance or valid predecessor chain is available.
    /// This follows the predecessor edges visible at this step. When A* reopens a vertex,
    /// its new predecessor can already shorten the route to a descendant whose distance
    /// label still reflects the old route. The two can differ until relaxation reaches it.
    /// Reading this snapshot does not advance the search. Use `settledPaths()` on a settling search
    /// to wait for the final distance and route to a destination.
    /// - Complexity: A valid route takes one predecessor lookup per edge. Cycle detection
    ///   uses constant extra space and a linear number of vertex comparisons.
    @inlinable
    public func recordedPath(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        guard !graph.hasRunOut, hasPath(to: destination), !graph.hasRunOut else { return nil }
        return GraphPath(from: source, to: destination, in: graph, predecessor: predecessorEdge(of:))
    }
}

extension GraphPath where Vertex: Equatable {
    /// A finite row bounds the number of steps. Without a bound, check for cycles as we walk.
    @inline(__always) @inlinable
    init?(
        from source: Vertex,
        to destination: Vertex,
        in graph: some IncidenceGraph<Vertex, Edge>,
        limit: Int? = nil,
        reversed: Bool = false,
        predecessor: (Vertex) -> Edge?
    ) {
        // Inlining this adapter keeps the predecessor lookup specialized inside the chain walk.
        var count = 0
        var checkpoint = destination
        self.init(
            rootedAt: source,
            to: destination,
            in: graph,
            reversed: reversed,
            following: { vertex in
                if let limit {
                    guard count < limit else { return nil }
                } else if count > 0 {
                    guard !graph.revisitsCheckpoint(vertex, after: count, checkpoint: &checkpoint, same: ==),
                        !graph.hasRunOut
                    else { return nil }
                }
                count += 1
                return predecessor(vertex)
            }
        )
    }
}

extension IncidenceGraph {
    /// Read one parent without walking the route. Looking up the incoming edge can itself cancel.
    @inlinable
    func predecessorSource(of incoming: @autoclosure () -> EdgeDescriptor?) -> VertexDescriptor? {
        guard !hasRunOut, let edge = incoming() else { return nil }
        return indexedValue(source(of: edge), or: nil)
    }

    /// Either endpoint can invoke client code, including on the last edge.
    @inline(__always) @inlinable
    func predecessorSource(
        of edge: EdgeDescriptor,
        endingAt vertex: VertexDescriptor,
        cancellation: GraphCancellation,
        same: ((VertexDescriptor, VertexDescriptor) -> Bool)?
    ) -> VertexDescriptor? {
        guard !cancellation.hasRunOut else { return nil }
        if let same {
            guard let end = destination(of: edge), !cancellation.hasRunOut,
                same(end, vertex), !cancellation.hasRunOut
            else { return nil }
        }
        guard let parent = source(of: edge), !cancellation.hasRunOut else { return nil }
        return parent
    }
}

extension IncidenceGraph where VertexDescriptor: Equatable {
    /// An incoming edge can extend a route only at its recorded destination.
    @inlinable
    func predecessorSource(of edge: EdgeDescriptor, endingAt vertex: VertexDescriptor, cancellation: GraphCancellation) -> VertexDescriptor? {
        predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation, same: ==)
    }
}

extension GraphPath where Vertex: Equatable {
    /// Follows a finite predecessor chain. The caller guarantees termination.
    @inlinable
    init?(
        rootedAt source: Vertex,
        to destination: Vertex,
        in graph: some IncidenceGraph<Vertex, Edge>,
        reversed: Bool = false,
        following predecessor: (Vertex) -> Edge?
    ) {
        let cancellation = GraphCancellation(type(of: graph))
        guard !cancellation.hasRunOut else { return nil }
        var current = destination
        var vertices = [destination]
        var edges: [Edge] = []
        while current != source {
            guard !cancellation.hasRunOut, let edge = predecessor(current),
                let previous = graph.predecessorSource(of: edge, endingAt: current, cancellation: cancellation)
            else { return nil }
            edges.append(edge)
            vertices.append(previous)
            current = previous
        }
        guard !cancellation.hasRunOut else { return nil }
        // For a reverse search the predecessor walk already follows the original edges.
        if reversed {
            self.init(source: destination, destination: source, vertices: vertices, edges: edges)
            return
        }
        vertices.reverse()
        edges.reverse()
        self.init(source: source, destination: destination, vertices: vertices, edges: edges)
    }
}
