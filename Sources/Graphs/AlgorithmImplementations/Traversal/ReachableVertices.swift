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
        var reached = Set(sources)
        var pending = Array(reached)
        while let vertex = pending.popLast() {
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), reached.insert(next).inserted else { continue }
                pending.append(next)
            }
        }
        return reached
    }
}
