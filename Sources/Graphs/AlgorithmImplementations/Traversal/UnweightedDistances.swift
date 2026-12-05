import DequeModule

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum number of edges from the source to each reachable vertex.
    ///
    /// The source has distance zero. Vertices outside its reachable component have no entry.
    /// - Complexity: O(V + E) time and O(V) space over the reachable vertices and edges.
    @inlinable
    public func unweightedDistances(from source: VertexDescriptor) -> [VertexDescriptor: Int] {
        var distances = [source: 0]
        var frontier: Deque = [source]
        while let vertex = frontier.popFirst() {
            let nextDistance = distances[vertex]! + 1
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), distances[next] == nil else { continue }
                distances[next] = nextDistance
                frontier.append(next)
            }
        }
        return distances
    }
}
