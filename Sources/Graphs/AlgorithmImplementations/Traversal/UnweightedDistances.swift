import DequeModule

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns the minimum number of edges from the source to the destination, or nil if it is unreachable.
    /// Both endpoints must be vertices of the graph. A vertex is zero edges from itself.
    @inlinable
    public func unweightedDistance(from source: VertexDescriptor, to destination: VertexDescriptor) -> Int? {
        unweightedDistance(from: source, to: destination, storingIn: SparseDistances<VertexDescriptor>())
    }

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
    /// Finds the distance between two vertices, stopping when the destination is first discovered.
    /// Supply a map containing nil for every vertex. The distance from a vertex to itself is zero.
    @inlinable
    public func unweightedDistance<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        storingIn emptyMap: Map
    ) -> Int? where VertexDescriptor: Equatable, Map.Key == VertexDescriptor, Map.Value == Int? {
        if source == destination { return 0 }
        return distances(from: source, storingIn: emptyMap, until: { $0 == destination })[destination]
    }

    /// Records minimum edge counts in a vertex property map, such as a grid's vertex map.
    /// Supply a map containing nil for every vertex. Unreachable vertices keep that value.
    @inlinable
    public func unweightedDistances<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map
    ) -> Map where Map.Key == VertexDescriptor, Map.Value == Int? {
        distances(from: source, storingIn: emptyMap, until: { _ in false })
    }

    @inlinable
    internal func distances<Map: MutablePropertyMap>(
        from source: VertexDescriptor,
        storingIn emptyMap: Map,
        until reachedDestination: (VertexDescriptor) -> Bool
    ) -> Map where Map.Key == VertexDescriptor, Map.Value == Int? {
        var distances = emptyMap
        distances[source] = 0
        var frontier: Deque = [(source, 0)]
        while let (vertex, depth) = frontier.popFirst() {
            for edge in outgoingEdges(of: vertex) {
                guard let next = destination(of: edge), distances[next] == nil else { continue }
                distances[next] = depth + 1
                if reachedDestination(next) { return distances }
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
