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
    /// - Complexity: The cost of obtaining the vertices plus one search in them. The search takes constant time on average
    ///   for the graphs that store or number their vertices. It can take O(n) for a graph product or a list of your own.
    @inlinable
    public func contains(vertex: VertexDescriptor) -> Bool {
        vertices().contains(vertex)
    }
}

extension VertexListGraph where Vertices: Collection {
    /// Counts the listed vertices using the collection's `count`.
    /// - Complexity: The cost of obtaining the collection plus O(1) for
    ///   random-access collections or O(n) for other collections.
    @inlinable
    public var vertexCount: Int { vertices().count }
}
