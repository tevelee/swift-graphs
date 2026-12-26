/// An adjacency matrix implementation of a graph.
///
/// Each column stores one bit per source vertex and the number of incoming edges.
/// The bit at row `i` in column `j` is set if there is an edge from vertex `i` to vertex `j`.
/// The matrix takes O(V²) space. Locating a vertex takes O(1) until a vertex is removed,
/// then O(log(g + 2)) for g gaps in the range of vertex identifiers.
///
/// Once the row and column are known, checking the cell takes O(1). Each row lists its
/// edges in column order. Finding an existing edge in that list takes O(log(k + 2)),
/// where k counts missing destination identifiers, including removed vertices.
///
/// Removing a vertex takes O(V²) time, including the work of removing
/// its row and column and compacting the list of edges.
///
/// - Note: This implementation is optimized for dense graphs where most vertex pairs
///   are connected. For sparse graphs, consider using `AdjacencyList` instead.
public struct AdjacencyMatrix {
    @usableFromInline
    var columns: [Column] = []
    // In the order of the columns.
    @usableFromInline
    internal var verticesStore: [Vertex] = []
    @usableFromInline
    internal var edgesStore: [Edge] = []
    // The vertices that each edge joins, in the same order.
    @usableFromInline
    internal var endpoints: [(source: Vertex, destination: Vertex)] = []
    @usableFromInline
    internal var rows: [Row] = []
    @usableFromInline
    internal var nextVertexId: Int = 0
    @usableFromInline
    internal var nextEdgeId: Int = 0
    @usableFromInline
    var vertexPropertyStorage: DictionaryPropertyMap<Vertex, VertexPropertyValues> = .init(defaultValue: .init())
    @usableFromInline
    var edgePropertyStorage: DictionaryPropertyMap<Edge, EdgePropertyValues> = .init(defaultValue: .init())

    // Low bits correspond to earlier sources. Unused high bits are always zero.
    @usableFromInline
    struct Column: Sendable {
        @usableFromInline var words: [UInt]
        @usableFromInline var degree = 0

        @inlinable
        init(wordCount: Int) {
            words = Array(repeating: 0, count: wordCount)
        }

        @inlinable
        subscript(source: Int) -> Bool {
            get { words[source / UInt.bitWidth] & (1 &<< source) != 0 }
            set {
                let word = source / UInt.bitWidth
                let mask: UInt = 1 &<< source
                guard (words[word] & mask != 0) != newValue else { return }
                words[word] ^= mask
                degree += newValue ? 1 : -1
            }
        }

        @usableFromInline
        mutating func removeSource(at index: Int, remaining: Int) {
            if self[index] { degree -= 1 }
            // Shift the suffix down by one bit, carrying the low bit of each
            // following word into the high bit of the preceding word.
            let first = index / UInt.bitWidth
            let prefix: UInt = (1 &<< index) - 1
            let unchanged = words[first] & prefix
            for i in first ..< words.count {
                let next = i + 1 < words.count ? words[i + 1] : 0
                words[i] = (words[i] >> 1) | (next << (UInt.bitWidth - 1))
            }
            words[first] = unchanged | (words[first] & ~prefix)
            if remaining.isMultiple(of: UInt.bitWidth) { words.removeLast() }
        }
    }

    // The outgoing edges of a vertex and their destinations, in the order of the columns.
    @usableFromInline
    struct Row: Sendable {
        @usableFromInline var destinations: [Vertex] = []
        @usableFromInline var edges: [Edge] = []

        @inlinable init() {}

        @inlinable
        func edge(to destination: Vertex) -> Edge? {
            destinations.serialPosition(of: destination).map { edges[$0] }
        }

        @inlinable
        mutating func insert(_ edge: Edge, to destination: Vertex) {
            let position = destinations.serialInsertionPosition(of: destination)
            destinations.insert(destination, at: position)
            edges.insert(edge, at: position)
        }

        @discardableResult
        @inlinable
        mutating func removeEdge(to destination: Vertex) -> Edge? {
            guard let position = destinations.serialPosition(of: destination) else { return nil }
            destinations.remove(at: position)
            return edges.remove(at: position)
        }
    }

    /// Creates a new empty adjacency matrix.
    @inlinable
    public init() {}
}

// The property values of a graph are Sendable from Swift 6.2.
#if compiler(>=6.2)
    extension AdjacencyMatrix: Sendable {}
#endif

extension AdjacencyMatrix.Vertex: SerialDescriptor {
    @usableFromInline var serialNumber: Int { _id }
}
extension AdjacencyMatrix.Edge: SerialDescriptor {
    @usableFromInline var serialNumber: Int { _id }
}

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
        guard let i = index(of: source), let j = index(of: destination), columns[j][i] else { return nil }
        return rows[i].edge(to: destination)
    }
}

extension AdjacencyMatrix: VertexListGraph {
    @inlinable
    public func vertices() -> UniqueElements<Vertex> { UniqueElements(serial: verticesStore) }

    @inlinable
    public var vertexCount: Int { verticesStore.count }
}

extension AdjacencyMatrix: EdgeListGraph {
    @inlinable
    public func edges() -> UniqueElements<Edge> { UniqueElements(serial: edgesStore) }

    @inlinable
    public var edgeCount: Int { edgesStore.count }
}

extension AdjacencyMatrix: IncidenceGraph {
    /// - Complexity: O(1) before removals, then O(log(g + 2)) for g missing vertex identifiers.
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> [Edge] { index(of: vertex).map { rows[$0].edges } ?? [] }

    @inlinable
    public func source(of edge: Edge) -> Vertex? { edgesStore.serialPosition(of: edge).map { endpoints[$0].source } }

    @inlinable
    public func destination(of edge: Edge) -> Vertex? { edgesStore.serialPosition(of: edge).map { endpoints[$0].destination } }

    /// - Complexity: O(1) before removals, then O(log(g + 2)) for g missing vertex identifiers.
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int { index(of: vertex).map { rows[$0].edges.count } ?? 0 }
}

extension AdjacencyMatrix: BidirectionalGraph {
    @inlinable
    public func incomingEdges(of vertex: Vertex) -> [Edge] {
        guard let j = index(of: vertex), columns[j].degree > 0 else { return [] }
        var result: [Edge] = []
        result.reserveCapacity(columns[j].degree)
        for (offset, word) in columns[j].words.enumerated() {
            var sources = word
            while sources != 0 {
                let i = offset * UInt.bitWidth + sources.trailingZeroBitCount
                if let edge = rows[i].edge(to: vertex) { result.append(edge) }
                sources &= sources - 1
            }
        }
        return result
    }

    /// - Complexity: O(1) before removals, then O(log(g + 2)) for g missing vertex identifiers.
    @inlinable
    public func inDegree(of vertex: Vertex) -> Int { index(of: vertex).map { columns[$0].degree } ?? 0 }
}

extension AdjacencyMatrix: MutableGraph {
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge? {
        guard let i = index(of: source), let j = index(of: destination) else { return nil }
        // Already exists; return the existing edge id
        if columns[j][i] { return rows[i].edge(to: destination) }
        columns[j][i] = true
        let e = Edge(_id: nextEdgeId)
        nextEdgeId &+= 1
        edgesStore.append(e)
        endpoints.append((source, destination))
        rows[i].insert(e, to: destination)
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
        guard let position = edgesStore.serialPosition(of: edge) else { return }
        edgesStore.remove(at: position)
        let (source, destination) = endpoints.remove(at: position)
        edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init())
        guard let i = index(of: source), let j = index(of: destination) else { return }
        columns[j][i] = false
        rows[i].removeEdge(to: destination)
    }

    @discardableResult
    @inlinable
    public mutating func addVertex() -> Vertex {
        let v = Vertex(_id: nextVertexId)
        nextVertexId &+= 1
        verticesStore.append(v)
        rows.append(Row())
        let source = columns.count
        if source.isMultiple(of: UInt.bitWidth) {
            for i in columns.indices { columns[i].words.append(0) }
        }
        columns.append(Column(wordCount: source / UInt.bitWidth + 1))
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
        vertexPropertyStorage.removeValue(forKey: vertex, defaultValue: .init())
        verticesStore.remove(at: index)
        let incoming = columns.remove(at: index)
        // Read the old source positions before removing the row. Its loop
        // belongs to the outgoing edges and must only be removed once.
        var incident = rows[index].edges
        for i in rows.indices where i != index && incoming[i] {
            if let edge = rows[i].removeEdge(to: vertex) { incident.append(edge) }
        }
        rows.remove(at: index)
        let remaining = columns.count
        for i in columns.indices { columns[i].removeSource(at: index, remaining: remaining) }

        for edge in incident { edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init()) }
        let positions = edgesStore.serialPositions(of: incident)
        edgesStore.remove(atAscending: positions)
        endpoints.remove(atAscending: positions)
    }
}

extension AdjacencyMatrix: AdjacencyGraph {
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> [Vertex] {
        index(of: vertex).map { rows[$0].destinations } ?? []
    }
}

extension AdjacencyMatrix: PropertyGraph {
    public typealias VertexProperties = VertexPropertyValues
    public typealias EdgeProperties = EdgePropertyValues

    #if compiler(>=6.2)
        @inlinable
        public subscript(vertex: Vertex) -> VertexPropertyValues {
            set { vertexPropertyStorage[vertex] = newValue }
            _read { yield vertexPropertyStorage[vertex] }
            _modify { yield &vertexPropertyStorage[vertex] }
        }

        @inlinable
        public subscript(edge: Edge) -> EdgePropertyValues {
            set { edgePropertyStorage[edge] = newValue }
            _read { yield edgePropertyStorage[edge] }
            _modify { yield &edgePropertyStorage[edge] }
        }
    #else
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
    #endif
}

extension AdjacencyMatrix: MutablePropertyGraph {}

extension AdjacencyMatrix {
    @inlinable
    func index(of v: Vertex) -> Int? { verticesStore.serialPosition(of: v) }
}
