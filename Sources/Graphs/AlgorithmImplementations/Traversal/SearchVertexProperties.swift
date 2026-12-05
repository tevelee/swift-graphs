import HashTreeCollections

/// Search results are snapshots. A later visit changes only the branches that lead to its vertices.
@usableFromInline
struct SearchVertexProperties<Vertex: Hashable>: MutablePropertyMap {
    @usableFromInline var vertices: TreeDictionary<Vertex, VertexPropertyValues> = [:]

    @inlinable init() {}

    @inlinable subscript(vertex: Vertex) -> VertexPropertyValues {
        get { vertices[vertex] ?? VertexPropertyValues() }
        set { vertices[vertex] = newValue }
    }
}
