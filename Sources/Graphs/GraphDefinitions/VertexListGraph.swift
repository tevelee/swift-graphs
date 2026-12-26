/// A protocol for graphs that provide access to all vertices.
///
/// A vertex list graph allows enumeration of all vertices in the graph and provides
/// the total vertex count. This is a fundamental capability for many graph algorithms
/// that need to process all vertices.
public protocol VertexListGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The type of sequence returned when querying all vertices.
    associatedtype Vertices: Sequence<VertexDescriptor>

    /// Returns all vertices in the graph.
    ///
    /// - Returns: A sequence of all vertex descriptors in the graph
    func vertices() -> Vertices

    /// The total number of vertices in the graph.
    var vertexCount: Int { get }
}

extension VertexListGraph where VertexDescriptor: Equatable {
    /// Returns whether the graph has the vertex.
    /// - Complexity: The cost of obtaining the vertices and calling `contains(_:)` on that sequence.
    ///   A hash table gives expected O(1) lookup. An array or a view without a membership shortcut can scan all V vertices.
    @inlinable
    public func contains(vertex: VertexDescriptor) -> Bool {
        guard GraphCancellation(Self.self).enabled else { return vertices().contains(vertex) }
        // A buffered listing can outlive its base iterator. Equality can also cancel on a match.
        return CancellableGraphView(base: self).vertices().contains(vertex) && !Task.isCancelled
    }
}

extension VertexListGraph where Vertices: Collection {
    /// Counts the listed vertices using the collection's `count`.
    /// - Complexity: The cost of obtaining the collection plus O(1) for
    ///   random-access collections or O(n) for other collections.
    @inlinable
    public var vertexCount: Int { vertices().count }
}
