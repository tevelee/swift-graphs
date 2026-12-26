extension VertexStorage {
    /// Creates an ordered vertex storage instance.
    @inlinable
    public static func ordered() -> OrderedVertexStorage where Self == OrderedVertexStorage {
        OrderedVertexStorage()
    }
}

/// Vertices in the order in which they were added.
///
/// This is the vertex storage of ``AdjacencyList``. It numbers the vertices one after another, so their descriptors stay sorted.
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
    var _vertices: [Vertex] = []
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
        UniqueElements(serial: _vertices)
    }

    /// Checks if a vertex exists in storage.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: `true` if the vertex exists, `false` otherwise
    @inlinable
    public func contains(_ vertex: Vertex) -> Bool {
        // Until a vertex is removed, the descriptors number every position.
        if _vertices.count == _nextId { return vertex._id >= 0 && vertex._id < _nextId }
        return _vertices.serialPosition(of: vertex) != nil
    }

    /// Adds a new vertex to storage.
    ///
    /// - Returns: The newly created vertex
    @inlinable
    public mutating func addVertex() -> Vertex {
        let vertex = Vertex(_id: _nextId)
        _nextId &+= 1
        _vertices.append(vertex)
        return vertex
    }

    /// Removes a vertex from storage.
    ///
    /// - Parameter vertex: The vertex to remove
    @inlinable
    public mutating func remove(vertex: Vertex) {
        if let position = _vertices.serialPosition(of: vertex) { _vertices.remove(at: position) }
    }

    /// Removes several vertices in one pass, because each separate removal shifts the vertices after it.
    ///
    /// - Complexity: O(V + *k* log *k*) for *k* input descriptors, including duplicates and absent vertices.
    @inlinable
    public mutating func remove(vertices: [Vertex]) {
        _vertices.remove(atAscending: _vertices.serialPositions(of: vertices))
    }

    /// Creates a new empty ordered vertex storage.
    @inlinable
    public init() {}
}

extension OrderedVertexStorage.Vertex: SerialDescriptor {
    @inlinable var serialNumber: Int { _id }
}

extension OrderedVertexStorage: Sendable {}
extension OrderedVertexStorage.Vertex: Sendable {}
extension OrderedVertexStorage.Vertex: Codable {}
