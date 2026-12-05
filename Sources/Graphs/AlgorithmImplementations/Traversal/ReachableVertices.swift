/// Returns the source and every vertex reachable by following the supplied successors.
///
/// Both callbacks run synchronously. The provider can read borrowed adjacency storage
/// and call `visit` once per neighbor. For example, `offsets` and `neighbors` can
/// be spans over a compressed sparse row graph.
///
/// ```swift
/// let reached = reachableVertices(from: start) { vertex, visit in
///     for index in offsets[vertex] ..< offsets[vertex + 1] {
///         visit(neighbors[index])
///     }
/// }
/// ```
@inlinable
public func reachableVertices<Vertex: Hashable>(
    from source: Vertex,
    forEachSuccessor: (Vertex, (Vertex) -> Void) -> Void
) -> Set<Vertex> {
    reachableVertices(fromAnyOf: CollectionOfOne(source), forEachSuccessor: forEachSuccessor)
}

/// Returns the union of the sources' reachable sets, expanding each distinct vertex once.
/// - Complexity: O(V + E) time and O(V) space over the reachable graph for constant-time edge access.
@inlinable
public func reachableVertices<Vertex: Hashable>(
    fromAnyOf sources: some Sequence<Vertex>,
    forEachSuccessor: (Vertex, (Vertex) -> Void) -> Void
) -> Set<Vertex> {
    var reached = Set(sources)
    var pending = Array(reached)
    while let vertex = pending.popLast() {
        forEachSuccessor(vertex) { next in
            if reached.insert(next).inserted { pending.append(next) }
        }
    }
    return reached
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// The source and every vertex reachable from it along outgoing edges.
    @inlinable
    public func reachableVertices(from source: VertexDescriptor) -> Set<VertexDescriptor> {
        reachableVertices(fromAnyOf: CollectionOfOne(source))
    }

    /// The union of the sources' reachable sets, visiting each vertex once.
    /// - Complexity: O(V + E) time and O(V) space over the reachable graph.
    @inlinable
    public func reachableVertices(fromAnyOf sources: some Sequence<VertexDescriptor>) -> Set<VertexDescriptor> {
        Graphs.reachableVertices(fromAnyOf: sources) { vertex, visit in
            for edge in outgoingEdges(of: vertex) {
                if let next = destination(of: edge) { visit(next) }
            }
        }
    }
}
