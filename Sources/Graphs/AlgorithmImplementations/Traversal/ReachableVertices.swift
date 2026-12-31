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
    reachableVertices(startingWith: Set(sources), forEachSuccessor: forEachSuccessor)
}

// A verifier can stop the shared search by throwing from the successor provider.
@inlinable
func reachableVertices<Vertex: Hashable>(
    startingWith sources: Set<Vertex>,
    forEachSuccessor: (Vertex, (Vertex) -> Void) throws -> Void
) rethrows -> Set<Vertex> {
    var reached = sources
    var pending = Array(reached)
    while let vertex = pending.popLast() {
        try forEachSuccessor(vertex) { next in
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

    /// Returns whether the destination can be reached from the source along outgoing edges.
    ///
    /// A vertex always reaches itself. The search stops at the destination. To ask about many destinations of one source,
    /// save `reachableVertices(from:)` instead.
    /// - Complexity: O(V + E) over the vertices that are no farther from the source than the destination.
    @inlinable
    public func hasPath(from source: VertexDescriptor, to destination: VertexDescriptor) -> Bool {
        unweightedDistance(from: source, to: destination) != nil
    }

    /// The union of the sources' reachable sets, visiting each vertex once.
    /// - Complexity: O(V + E) time and O(V) space over the reachable graph.
    @inlinable
    public func reachableVertices(fromAnyOf sources: some Sequence<VertexDescriptor>) -> Set<VertexDescriptor> {
        let cancellation = GraphCancellation(Self.self)
        var reached = cancellation.enabled ? Set(cancellation.elements(sources)) : Set(sources)
        guard !cancellation.hasRunOut else { return [] }
        expandReachability(from: Array(reached), into: &reached)
        return cancellation.hasRunOut ? [] : reached
    }

    /// The seeds are already in the reached set. Reuse that set across branches
    /// of a reduction or stop at the last incident vertex of an Eulerian graph.
    @inlinable
    func expandReachability(
        from seeds: [VertexDescriptor],
        into reached: inout Set<VertexDescriptor>,
        untilCount limit: Int = .max,
        allowing: (VertexDescriptor) -> Bool = { _ in true }
    ) {
        let cancellation = GraphCancellation(Self.self)
        func expand<Row: Sequence>(_ entries: (VertexDescriptor) -> Row, project: (Row.Element) -> VertexDescriptor?) {
            var pending = seeds
            while !cancellation.hasRunOut, let vertex = pending.popLast() {
                for entry in entries(vertex) {
                    guard let next = project(entry), allowing(next), !cancellation.hasRunOut, reached.insert(next).inserted else { continue }
                    if reached.count == limit { return }
                    pending.append(next)
                }
            }
        }
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            if let rows = contiguousOutgoingRows() { return expand(rows, project: destination) }
        #endif
        if !cancellation.enabled { return expand(outgoingEdges, project: destination) }
        expand({ successors(of: $0) }, project: { $0 })
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the vertices visited by the supplied traversal, including any traversal policy it applies.
    @inlinable
    public func reachableVertices(
        from source: VertexDescriptor,
        using algorithm: some TraversalAlgorithm<Self>
    ) -> Set<VertexDescriptor> {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return [] }
        let vertices = traverse(from: source, using: algorithm).vertices
        guard cancellation.enabled else { return Set(vertices) }
        let reached = Set(cancellation.elements(vertices))
        return cancellation.hasRunOut ? [] : reached
    }

    /// Unions the results of one traversal per distinct source, in source order.
    /// Each traversal starts afresh so that depth limits and source-dependent policies apply independently.
    /// Built-in traversals share single-pass outgoing rows across sources. They can
    /// retain up to O(V + E) input while the query runs. Keep the graph stable.
    @inlinable
    public func reachableVertices(
        fromAnyOf sources: some Sequence<VertexDescriptor>,
        using algorithm: some TraversalAlgorithm<Self>
    ) -> Set<VertexDescriptor> {
        let traversal = SearchRows<Self>.needsReplay ? sharingIncidences(of: algorithm) ?? algorithm : algorithm
        var started = Set<VertexDescriptor>()
        var reached = Set<VertexDescriptor>()
        let cancellation = GraphCancellation(Self.self)
        for source in cancellation.elements(sources) where started.insert(source).inserted {
            guard !cancellation.hasRunOut else { return [] }
            let vertices = traverse(from: source, using: traversal).vertices
            if cancellation.enabled {
                reached.formUnion(cancellation.elements(vertices))
            } else {
                reached.formUnion(vertices)
            }
        }
        return cancellation.hasRunOut ? [] : reached
    }
}
