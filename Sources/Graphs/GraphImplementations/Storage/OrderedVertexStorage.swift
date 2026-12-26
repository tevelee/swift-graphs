import OrderedCollections

extension VertexStorage {
    /// Creates an ordered vertex storage instance.
    @inlinable
    public static func ordered() -> OrderedVertexStorage where Self == OrderedVertexStorage {
        OrderedVertexStorage()
    }
}

/// A vertex storage implementation using an ordered set.
///
/// This implementation maintains vertices in insertion order and provides
/// efficient lookup and iteration. It's commonly used as the default
/// vertex storage for adjacency list graphs.
public struct OrderedVertexStorage: VertexStorage {
    /// A vertex in the ordered vertex storage.
    public struct Vertex: Identifiable, Hashable {
        @usableFromInline
        let _id: Int
        public var id: some Hashable { _id }
        @inlinable
        public init(_id: Int) { self._id = _id }
        @inlinable
        public func _rawHashValue(seed: Int) -> Int { descriptorHash(_id, seed: seed) }
    }

    @usableFromInline
    var _vertices: OrderedSet<Vertex> = []
    @usableFromInline
    var _nextId: Int = 0

    /// The number of vertices in storage.
    @inlinable
    public var vertexCount: Int {
        _vertices.count
    }

    /// Returns all vertices in storage.
    @inlinable
    public func vertices() -> UniqueElements<Vertex> {
        UniqueElements(_vertices)
    }

    /// Checks if a vertex exists in storage.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: `true` if the vertex exists, `false` otherwise
    @inlinable
    public func contains(_ vertex: Vertex) -> Bool {
        // Until a vertex is removed, the descriptors number every position.
        if _vertices.count == _nextId { return vertex._id >= 0 && vertex._id < _nextId }
        return _vertices.contains(vertex)
    }

    /// Adds a new vertex to storage.
    ///
    /// - Returns: The newly created vertex
    @inlinable
    public mutating func addVertex() -> Vertex {
        let vertex = Vertex(_id: _nextId)
        _nextId &+= 1
        _vertices.updateOrAppend(vertex)
        return vertex
    }

    /// Removes a vertex from storage.
    ///
    /// - Parameter vertex: The vertex to remove
    @inlinable
    public mutating func remove(vertex: Vertex) {
        _vertices.remove(vertex)
    }

    /// Removes several vertices in one pass, because each separate removal shifts the vertices after it.
    ///
    /// - Complexity: O(V).
    @inlinable
    public mutating func remove(vertices: [Vertex]) {
        guard !vertices.isEmpty else { return }
        _vertices.removeAll(where: Set(vertices).contains)
    }

    /// Creates a new empty ordered vertex storage.
    @inlinable
    public init() {}
}

extension OrderedVertexStorage: Sendable {}
extension OrderedVertexStorage.Vertex: Sendable {}
extension OrderedVertexStorage.Vertex: Codable {}
