import OrderedCollections

extension KeyedGraph: Equatable where VertexValue == Void, EdgeValue: Equatable {
    /// Returns whether two graphs have the same vertices, and the same edges with equal values.
    ///
    /// The order in which vertices and edges were added does not matter, and neither do the edge descriptors.
    /// Parallel edges count separately.
    /// - Complexity: Expected O(V + E), plus the square of the number of parallel edges between any two vertices.
    @inlinable
    public static func == (one: Self, two: Self) -> Bool {
        one.matches(two) { _, _ in true }
    }
}

// `Void` cannot conform to `Equatable`, and a type can have only one conditional conformance. The one above serves `WeightedGraph`,
// so a graph with vertex values has the operators alone.
extension KeyedGraph where VertexValue: Equatable, EdgeValue: Equatable {
    /// Returns whether two graphs have the same vertices and edges, all with equal values.
    ///
    /// The order in which vertices and edges were added does not matter, and neither do the edge descriptors.
    /// Parallel edges count separately.
    /// - Complexity: Expected O(V + E), plus the square of the number of parallel edges between any two vertices.
    @inlinable
    public static func == (one: Self, two: Self) -> Bool {
        one.matches(two, vertexValues: ==)
    }

    /// Returns whether two graphs differ in a vertex, an edge or a value.
    @inlinable
    public static func != (one: Self, two: Self) -> Bool {
        !(one == two)
    }
}

extension KeyedGraph where EdgeValue: Equatable {
    @inlinable
    func matches(_ other: Self, vertexValues areEqual: (VertexValue, VertexValue) -> Bool) -> Bool {
        guard vertexCount == other.vertexCount, edgeCount == other.edgeCount else { return false }
        return storage.allSatisfy { key, vertex in
            guard let match = other.storage[key], areEqual(vertex.value, match.value) else { return false }
            return hasSameEdges(vertex.outgoing, match.outgoing) { self[$0] == other[$1] }
        }
    }
}

extension InlineGraph: Equatable where Edge: Equatable {
    /// Returns whether two graphs have the same vertices and equal edges.
    ///
    /// The order in which vertices and edges were added does not matter. Repeated edges count separately.
    /// - Complexity: Expected O(V + E), plus the square of the number of parallel edges between any two vertices.
    @inlinable
    public static func == (one: Self, two: Self) -> Bool {
        guard one.vertexCount == two.vertexCount else { return false }
        return one.adjacency.allSatisfy { vertex, edges in
            guard let match = two.adjacency[vertex] else { return false }
            return hasSameEdges(edges, match, by: ==)
        }
    }
}

/// Compares the edges leaving one vertex in two graphs, whatever their order.
@inlinable
func hasSameEdges<Edge: EdgeProtocol>(_ one: [Edge], _ two: [Edge], by areEqual: (Edge, Edge) -> Bool) -> Bool where Edge.Vertex: Hashable {
    guard one.count == two.count else { return false }
    // Graphs built the same way list their edges in the same order.
    if zip(one, two).allSatisfy({ $0.destination == $1.destination && areEqual($0, $1) }) { return true }
    var unmatched = Dictionary(grouping: two, by: \.destination)
    for edge in one {
        guard let index = unmatched[edge.destination]?.firstIndex(where: { areEqual(edge, $0) }) else { return false }
        unmatched[edge.destination]?.remove(at: index)
    }
    return true
}
