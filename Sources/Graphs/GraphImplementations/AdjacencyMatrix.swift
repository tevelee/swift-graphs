import OrderedCollections

/// An adjacency matrix implementation of a graph.
///
/// This implementation uses a square boolean matrix to represent graph connectivity,
/// where `matrix[i][j]` is `true` if there is an edge from vertex `i` to vertex `j`.
/// This provides O(1) edge existence checks but O(V²) space complexity.
///
/// Removing a vertex takes O(V²) time on average, including the work of removing
/// its row and column and compacting the ordered edge table.
///
/// - Note: This implementation is optimized for dense graphs where most vertex pairs
///   are connected. For sparse graphs, consider using `AdjacencyList` instead.
public struct AdjacencyMatrix {
    // Square matrix (bool presence). For multigraphs, switch to Int counts or edge lists per cell.
    @usableFromInline
    internal var matrix: [[Bool]] = []
    @usableFromInline
    internal var verticesStore: OrderedSet<Vertex> = []
    @usableFromInline
    internal var edgesStore: OrderedDictionary<Edge, (source: Vertex, destination: Vertex)> = [:]
    // Performance optimization: O(1) edge lookup by (source, destination) pair
    @usableFromInline
    internal var edgeLookup: [Vertex: [Vertex: Edge]] = [:]
    @usableFromInline
    internal var nextVertexId: Int = 0
    @usableFromInline
    internal var nextEdgeId: Int = 0
    @usableFromInline
    var vertexPropertyStorage: DictionaryPropertyMap<Vertex, VertexPropertyValues> = .init(defaultValue: .init())
    @usableFromInline
    var edgePropertyStorage: DictionaryPropertyMap<Edge, EdgePropertyValues> = .init(defaultValue: .init())

    /// Creates a new empty adjacency matrix.
    @inlinable
    public init() {}
}

// The property values of a graph are Sendable from Swift 6.2.
#if compiler(>=6.2)
    extension AdjacencyMatrix: Sendable {}
#endif

extension AdjacencyMatrix: Graph {
    /// A vertex in the adjacency matrix graph.
    public struct Vertex: Identifiable, Hashable, Sendable {
        @usableFromInline
        let _id: Int
        public var id: some Hashable { _id }
        @usableFromInline
        init(_id: Int) { self._id = _id }
        @inlinable
        public func _rawHashValue(seed: Int) -> Int { descriptorHash(_id, seed: seed) }
    }

    /// An edge in the adjacency matrix graph.
    public struct Edge: Identifiable, Hashable, Sendable {
        @usableFromInline
        let _id: Int
        public var id: some Hashable { _id }
        @usableFromInline
        init(_id: Int) { self._id = _id }
        @inlinable
        public func _rawHashValue(seed: Int) -> Int { descriptorHash(_id, seed: seed) }
    }

    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = Edge
}

extension AdjacencyMatrix: EdgeLookupGraph {
    @inlinable
    public func edge(from source: Vertex, to destination: Vertex) -> Edge? {
        edgeLookup[source]?[destination]
    }
}

extension AdjacencyMatrix: VertexListGraph {
    @inlinable
    public func vertices() -> UniqueElements<Vertex> { UniqueElements(verticesStore) }

    @inlinable
    public var vertexCount: Int { verticesStore.count }
}

extension AdjacencyMatrix: EdgeListGraph {
    @inlinable
    public func edges() -> UniqueElements<Edge> { UniqueElements(edgesStore.keys) }

    @inlinable
    public var edgeCount: Int { edgesStore.count }
}

extension AdjacencyMatrix: IncidenceGraph {
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> [Edge] {
        guard let row = edgeLookup[vertex], let i = index(of: vertex) else { return [] }
        var result: [Edge] = []
        result.reserveCapacity(row.count)
        for j in matrix.indices where matrix[i][j] {
            if let edge = row[verticesStore[j]] { result.append(edge) }
        }
        return result
    }

    @inlinable
    public func source(of edge: Edge) -> Vertex? { edgesStore[edge]?.source }

    @inlinable
    public func destination(of edge: Edge) -> Vertex? { edgesStore[edge]?.destination }

    /// - Complexity: O(1) on average.
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int { edgeLookup[vertex]?.count ?? 0 }
}

extension AdjacencyMatrix: BidirectionalGraph {
    @inlinable
    public func incomingEdges(of vertex: Vertex) -> [Edge] {
        guard !edgesStore.isEmpty, let j = index(of: vertex) else { return [] }
        var result: [Edge] = []
        for i in matrix.indices where matrix[i][j] {
            if let edge = edgeLookup[verticesStore[i]]?[vertex] { result.append(edge) }
        }
        return result
    }

    /// - Complexity: O(V), with constant extra space.
    @inlinable
    public func inDegree(of vertex: Vertex) -> Int {
        guard !edgesStore.isEmpty, let j = index(of: vertex) else { return 0 }
        var count = 0
        for row in matrix where row[j] { count += 1 }
        return count
    }
}

extension AdjacencyMatrix: MutableGraph {
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge? {
        guard let i = index(of: source), let j = index(of: destination) else { return nil }
        if matrix[i][j] {
            // Already exists; return the existing edge id
            if let e = edgeLookup[source]?[destination] { return e }
        }
        matrix[i][j] = true
        let e = Edge(_id: nextEdgeId)
        nextEdgeId &+= 1
        edgesStore[e] = (source, destination)
        // Update the O(1) lookup table
        edgeLookup[source, default: [:]][destination] = e
        return e
    }

    #if swift(>=6.2)
        /// Removes an edge and its properties.
        @inlinable
        public mutating func remove(edge: consuming Edge) { removeStoredEdge(edge) }
    #else
        /// Removes an edge and its properties.
        @inlinable
        public mutating func remove(edge: Edge) { removeStoredEdge(edge) }
    #endif

    @inlinable
    mutating func removeStoredEdge(_ edge: Edge) {
        guard let ep = edgesStore.removeValue(forKey: edge) else { return }
        edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init())
        if let i = index(of: ep.source), let j = index(of: ep.destination) { matrix[i][j] = false }
        edgeLookup[ep.source]?[ep.destination] = nil
        if edgeLookup[ep.source]?.isEmpty == true { edgeLookup[ep.source] = nil }
    }

    @inlinable
    public mutating func addVertex() -> Vertex {
        let v = Vertex(_id: nextVertexId)
        nextVertexId &+= 1
        verticesStore.updateOrAppend(v)
        // Grow matrix
        let n = verticesStore.count
        for i in 0 ..< matrix.count { matrix[i].append(false) }
        matrix.append(Array(repeating: false, count: n))
        return v
    }

    #if swift(>=6.2)
        /// Removes a vertex, its incident edges and their properties.
        @inlinable
        public mutating func remove(vertex: consuming Vertex) { removeStoredVertex(vertex) }
    #else
        /// Removes a vertex, its incident edges and their properties.
        @inlinable
        public mutating func remove(vertex: Vertex) { removeStoredVertex(vertex) }
    #endif

    @usableFromInline
    mutating func removeStoredVertex(_ vertex: Vertex) {
        guard let index = index(of: vertex) else { return }
        // Take the whole row first so the column below excludes the loop.
        var incident: [Edge] = []
        if let row = edgeLookup.removeValue(forKey: vertex) {
            incident.append(contentsOf: row.values)
        }
        vertexPropertyStorage.removeValue(forKey: vertex, defaultValue: .init())
        verticesStore.remove(at: index)
        matrix.remove(at: index)
        for i in matrix.indices {
            guard matrix[i].remove(at: index) else { continue }
            let source = verticesStore[i]
            if let edge = edgeLookup[source]?.removeValue(forKey: vertex) {
                incident.append(edge)
            }
            if edgeLookup[source]?.isEmpty == true { edgeLookup[source] = nil }
        }

        for edge in incident { edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init()) }
        // For one or two edges, direct removal avoids rebuilding the entire table.
        if incident.count <= 2 {
            for edge in incident { edgesStore.removeValue(forKey: edge) }
        } else {
            // Compact once instead of shifting the surviving suffix for every edge.
            edgesStore.removeAll { _, endpoints in
                endpoints.source == vertex || endpoints.destination == vertex
            }
        }
    }
}

extension AdjacencyMatrix: AdjacencyGraph {
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> [Vertex] {
        // Read the row directly. Looking up each edge would hash its descriptor.
        guard outDegree(of: vertex) > 0, let index = index(of: vertex) else { return [] }
        return zip(verticesStore, matrix[index]).compactMap { $1 ? $0 : nil }
    }
}

extension AdjacencyMatrix: PropertyGraph {
    public typealias VertexProperties = VertexPropertyValues
    public typealias EdgeProperties = EdgePropertyValues

    @inlinable
    public subscript(vertex: Vertex) -> VertexPropertyValues {
        get { vertexPropertyStorage[vertex] }
        set { vertexPropertyStorage[vertex] = newValue }
    }

    @inlinable
    public subscript(edge: Edge) -> EdgePropertyValues {
        get { edgePropertyStorage[edge] }
        set { edgePropertyStorage[edge] = newValue }
    }
}

extension AdjacencyMatrix: MutablePropertyGraph {}

extension AdjacencyMatrix {
    @usableFromInline
    func index(of v: Vertex) -> Int? { verticesStore.firstIndex(of: v) }
}
