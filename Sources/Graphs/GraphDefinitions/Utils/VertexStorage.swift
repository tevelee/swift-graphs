/// Stores the vertices of a graph and creates their descriptors.
public protocol VertexStorage<Vertex> {
    /// The type that identifies a vertex.
    associatedtype Vertex: Hashable
    /// The sequence returned when enumerating all vertices.
    associatedtype Vertices: Sequence<Vertex>

    /// Adds a vertex and returns its descriptor.
    mutating func addVertex() -> Vertex
    /// Removes a vertex. Nothing changes if it is absent.
    mutating func remove(vertex: Vertex)
    /// Removes several vertices and skips any that are absent.
    ///
    /// The default removes one vertex at a time.
    mutating func remove(vertices: [Vertex])
    /// Whether the storage has this vertex.
    func contains(_ vertex: Vertex) -> Bool
    /// Every vertex in the storage.
    func vertices() -> Vertices
    /// The number of vertices.
    var vertexCount: Int { get }
}

extension VertexStorage {
    /// Removes the vertices one at a time.
    @inlinable
    public mutating func remove(vertices: [Vertex]) {
        for vertex in vertices { remove(vertex: vertex) }
    }
}
