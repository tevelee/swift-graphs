import OrderedCollections

public protocol VertexStorage {
    associatedtype Vertex: Hashable
    associatedtype Vertices: Sequence<Vertex>

    mutating func addVertex() -> Vertex
    mutating func remove(vertex: Vertex)
    /// Removes several vertices and skips any that are absent.
    ///
    /// The default removes one vertex at a time.
    mutating func remove(vertices: OrderedSet<Vertex>)
    func contains(_ vertex: Vertex) -> Bool
    func vertices() -> Vertices
    var vertexCount: Int { get }
}

extension VertexStorage {
    /// Removes the vertices one at a time.
    @inlinable
    public mutating func remove(vertices: OrderedSet<Vertex>) {
        for vertex in vertices { remove(vertex: vertex) }
    }
}
