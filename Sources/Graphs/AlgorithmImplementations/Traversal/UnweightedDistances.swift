import DequeModule

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum number of edges from the source to each reachable vertex.
    ///
    /// The source has distance zero. Vertices outside its reachable component have no entry.
    /// - Complexity: O(V + E) time and O(V) space over the reachable vertices and edges.
    @inlinable
    public func unweightedDistances(from source: VertexDescriptor) -> [VertexDescriptor: Int] {
        unweightedDistances(from: source, storingIn: SparseDistances<VertexDescriptor>()).values
    }
}

extension IncidenceGraph {
    /// Records minimum edge counts in a vertex property map, such as a grid's vertex map.
    /// Supply a map containing nil for every vertex. Unreachable vertices keep that value.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map
    ) -> Map where Map.Key == VertexDescriptor, Map.Value == Int? {
        var distances = emptyMap
        distances[source] = 0
        var frontier: Deque = [(source, 0)]
        while let (vertex, depth) = frontier.popFirst() {
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), distances[next] == nil else { continue }
                distances[next] = depth + 1
                frontier.append((next, depth + 1))
            }
        }
        return distances
    }
}

@usableFromInline
struct SparseDistances<Vertex: Hashable>: MutablePropertyMap {
    @usableFromInline var values: [Vertex: Int] = [:]
    @inlinable init() {}

    @inlinable subscript(vertex: Vertex) -> Int? {
        get { values[vertex] }
        set { values[vertex] = newValue }
    }
}
