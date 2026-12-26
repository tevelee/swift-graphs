import OrderedCollections

/// A directed graph whose vertices are the caller's own keys, with a value stored on every vertex and edge.
///
/// Use this type when an application already has identifiers, such as module names or database keys,
/// and the data attached to them changes over time. Updating a value leaves the graph structure alone,
/// because only the key identifies a vertex.
///
/// ```swift
/// var modules = KeyedGraph<String, Module, Dependency>()
/// modules["App"] = Module(version: 1)
/// modules["Core"] = Module(version: 4)
/// modules.addEdge(from: "App", to: "Core", value: Dependency(kind: .build))
///
/// modules["Core"]?.version = 5
/// let affected = modules.reversed().reachableVertices(from: "Core")
/// ```
///
/// Edges are stored with both endpoints, so the graph can be followed backward. Parallel edges are
/// distinct and keep separate values. Vertices and the edges of each vertex keep their insertion order.
///
/// Use saved paths with the graph that produced them. Removing an edge invalidates its descriptor.
/// Adding edges or changing costs can change the shortest path even when every saved edge is still live.
///
/// - Complexity: Adding a vertex or an edge takes constant time on average. Removing an edge is linear in the
///   degrees of its endpoints. Removing a vertex takes expected time linear in the vertex count, its incident
///   edges, and the incoming degrees of its distinct successors and outgoing degrees of its distinct predecessors.
public struct KeyedGraph<Key: Hashable, VertexValue, EdgeValue> {
    @usableFromInline
    struct Vertex {
        @usableFromInline var value: VertexValue
        @usableFromInline var outgoing: [KeyedEdge<Key>] = []
        @usableFromInline var incoming: [KeyedEdge<Key>] = []

        @usableFromInline
        init(value: VertexValue) {
            self.value = value
        }
    }

    @usableFromInline var storage: OrderedDictionary<Key, Vertex> = [:]
    @usableFromInline var edgeValues: [KeyedEdge<Key>: EdgeValue] = [:]
    // Never reused, so a removed edge cannot come back as another one.
    @usableFromInline var nextEdgeID = 0

    /// Creates an empty graph.
    @inlinable
    public init() {}

    @usableFromInline
    init(minimumVertexCapacity: Int) {
        storage.reserveCapacity(minimumVertexCapacity)
    }

    /// Creates a graph with one vertex per value and no edges.
    ///
    /// - Parameters:
    ///   - values: The values to store, in vertex order.
    ///   - key: Returns the key that identifies a value. A later value replaces an earlier one with the same key.
    @inlinable
    public init(vertices values: some Sequence<VertexValue>, key: (VertexValue) throws -> Key) rethrows {
        for value in values { self[try key(value)] = value }
    }
}

/// Identifies one edge of a ``KeyedGraph``.
///
/// Parallel edges have equal endpoints and remain distinct. A descriptor stays valid until its edge is removed.
public struct KeyedEdge<Key: Hashable>: EdgeProtocol, Hashable {
    /// The key of the vertex the edge leaves.
    public let source: Key
    /// The key of the vertex the edge enters.
    public let destination: Key
    @usableFromInline let id: Int

    @usableFromInline
    init(source: Key, destination: Key, id: Int) {
        self.source = source
        self.destination = destination
        self.id = id
    }

    /// Hashes the identity of the edge within its graph.
    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    @inlinable
    public func _rawHashValue(seed: Int) -> Int { descriptorHash(id, seed: seed) }
}

extension KeyedEdge: Sendable where Key: Sendable {}
extension KeyedGraph.Vertex: Sendable where Key: Sendable, VertexValue: Sendable {}
extension KeyedGraph: Sendable where Key: Sendable, VertexValue: Sendable, EdgeValue: Sendable {}

// MARK: - Values

extension KeyedGraph {
    /// The value stored for a key, or `nil` when the graph has no such vertex.
    ///
    /// Assigning a value adds the vertex or replaces its value and keeps its edges.
    /// Assigning `nil` removes the vertex together with every edge that touches it.
    @inlinable
    public subscript(key: Key) -> VertexValue? {
        get { storage[key]?.value }
        set {
            guard let newValue else { return remove(vertex: key) }
            storage[key, default: Vertex(value: newValue)].value = newValue
        }
    }

    /// The value stored on an edge.
    ///
    /// - Precondition: The edge belongs to the graph. Use ``contains(edge:)`` for a descriptor whose edge may have been removed.
    public subscript(edge: KeyedEdge<Key>) -> EdgeValue {
        @inlinable get {
            guard let value = edgeValues[edge] else { preconditionFailure("The edge is not in the graph") }
            return value
        }
        @inlinable set {
            precondition(edgeValues[edge] != nil, "The edge is not in the graph")
            edgeValues[edge] = newValue
        }
        @inlinable _modify {
            guard let index = edgeValues.index(forKey: edge) else { preconditionFailure("The edge is not in the graph") }
            yield &edgeValues.values[index]
        }
    }

    /// The value of the earliest edge from source to destination, or nil if there is none.
    /// Use `updateFirstEdge(from:to:value:)` to replace it and `removeEdges(from:to:)` to remove every match.
    @inlinable
    public subscript(from source: Key, to destination: Key) -> EdgeValue? {
        edge(from: source, to: destination).map { self[$0] }
    }

    /// Replaces the earliest matching value, preserving its descriptor, or adds an edge.
    /// A weighted graph also adds any missing endpoints. A graph with vertex values
    /// returns nil if an endpoint is missing.
    @discardableResult
    @inlinable
    public mutating func updateFirstEdge(from source: Key, to destination: Key, value: EdgeValue) -> KeyedEdge<Key>? {
        guard let edge = edge(from: source, to: destination) else {
            return addEdge(from: source, to: destination, value: value)
        }
        self[edge] = value
        return edge
    }

    /// Removes every edge from source to destination and keeps both vertices.
    /// Use `remove(edge:)` to remove just one parallel edge.
    /// - Complexity: With unique storage, expected time linear in the two incidence rows.
    @inlinable
    public mutating func removeEdges(from source: Key, to destination: Key) {
        guard let start = storage.index(forKey: source), let end = storage.index(forKey: destination) else { return }
        storage.values[start].outgoing.removeAll { edge in
            guard edge.destination == destination else { return false }
            edgeValues[edge] = nil
            return true
        }
        storage.values[end].incoming.removeAll { $0.source == source }
    }

    /// The value of the edge from one vertex to another, or a default when none connects them.
    ///
    /// Changing the value adds the missing edge first, so this can count or total repeated pairs:
    ///
    /// ```swift
    /// var trips = WeightedGraph<String, Int>()
    /// for ride in rides { trips[from: ride.start, to: ride.end, default: 0] += 1 }
    /// ```
    ///
    /// Among parallel edges, this uses the earliest one.
    ///
    /// - Precondition: A graph with vertex values has both vertices before you add an edge between them.
    @inlinable
    public subscript(from source: Key, to destination: Key, default defaultValue: @autoclosure () -> EdgeValue) -> EdgeValue {
        get { self[from: source, to: destination] ?? defaultValue() }
        _modify {
            let edge = edge(from: source, to: destination) ?? insertEdge(from: source, to: destination, value: defaultValue())
            yield &self[edge]
        }
    }

    @discardableResult
    @inlinable
    mutating func insertEdge(from source: Key, to destination: Key, value: EdgeValue) -> KeyedEdge<Key> {
        let added: KeyedEdge<Key>? = addEdge(from: source, to: destination, value: value)
        guard let added else { preconditionFailure("Add both vertices before the edge between them") }
        return added
    }

    /// Returns whether the graph has a vertex with the given key.
    @inlinable
    public func contains(vertex key: Key) -> Bool {
        storage[key] != nil
    }

    /// Returns whether the edge is still in the graph.
    @inlinable
    public func contains(edge: KeyedEdge<Key>) -> Bool {
        edgeValues[edge] != nil
    }
}

// MARK: - Structure

extension KeyedGraph {
    /// Adds an edge between two existing vertices, alongside any edge that already connects them.
    ///
    /// A ``WeightedGraph`` stores nothing on its vertices, so it adds a missing endpoint instead.
    ///
    /// - Returns: The new edge, or `nil` when either vertex is missing.
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Key, to destination: Key, value: EdgeValue) -> KeyedEdge<Key>? {
        // An optional context selects this method for a `WeightedGraph` too. Both spellings must add the edge.
        if VertexValue.self == Void.self, let void = () as? VertexValue {
            let sourceIndex = index(of: source, addingWith: void)
            let destinationIndex = index(of: destination, addingWith: void)
            return appendEdge(from: source, at: sourceIndex, to: destination, at: destinationIndex, value: value)
        }
        guard let sourceIndex = storage.index(forKey: source),
            let destinationIndex = storage.index(forKey: destination)
        else { return nil }
        return appendEdge(from: source, at: sourceIndex, to: destination, at: destinationIndex, value: value)
    }

    /// The position of a vertex, which is added with the given value if it is missing.
    @inlinable
    mutating func index(of key: Key, addingWith value: VertexValue) -> Int {
        if let index = storage.index(forKey: key) { return index }
        storage[key] = Vertex(value: value)
        return storage.count - 1
    }

    @inlinable
    mutating func appendEdge(
        from source: Key,
        at sourceIndex: Int,
        to destination: Key,
        at destinationIndex: Int,
        value: EdgeValue
    ) -> KeyedEdge<Key> {
        let edge = KeyedEdge(source: source, destination: destination, id: nextEdgeID)
        nextEdgeID += 1
        storage.values[sourceIndex].outgoing.append(edge)
        storage.values[destinationIndex].incoming.append(edge)
        edgeValues[edge] = value
        return edge
    }

    /// Removes an edge and its value. An edge that is not in the graph is ignored.
    /// - Complexity: With unique storage, logarithmic search in each incidence row
    ///   plus linear work in the number of entries following the removed edge on average.
    @inlinable
    public mutating func remove(edge: KeyedEdge<Key>) {
        guard edgeValues.removeValue(forKey: edge) != nil else { return }
        guard let source = storage.index(forKey: edge.source),
            let destination = storage.index(forKey: edge.destination)
        else { preconditionFailure("Missing endpoint for a stored edge") }
        Self.remove(edge, from: &storage.values[source].outgoing)
        Self.remove(edge, from: &storage.values[destination].incoming)
    }

    // The value lookup validated both endpoints. Within this graph the ID is
    // unique, and both rows stay in increasing ID order after removals.
    @inlinable
    static func remove(_ edge: KeyedEdge<Key>, from row: inout [KeyedEdge<Key>]) {
        var low = 0
        var high = row.count
        while low < high {
            let mid = low + (high - low) / 2
            let id = row[mid].id
            if id == edge.id {
                row.remove(at: mid)
                return
            }
            if id < edge.id {
                low = mid + 1
            } else {
                high = mid
            }
        }
        preconditionFailure("Missing incidence for a stored edge")
    }

    /// Removes a vertex, its value, and every edge that touches it. A key that is not in the graph is ignored.
    @inlinable
    public mutating func remove(vertex key: Key) {
        guard let vertex = storage.removeValue(forKey: key) else { return }
        // A neighbor's first incident edge clears the values of all parallel
        // edges in its row. Later occurrences can skip the row entirely.
        for edge in vertex.outgoing where edgeValues[edge] != nil {
            guard let index = storage.index(forKey: edge.destination) else {
                // Both rows of a loop left the graph with the vertex.
                edgeValues[edge] = nil
                continue
            }
            storage.values[index].incoming.removeAll { candidate in
                guard candidate.source == key else { return false }
                edgeValues[candidate] = nil
                return true
            }
        }
        for edge in vertex.incoming where edgeValues[edge] != nil {
            guard let index = storage.index(forKey: edge.source) else { continue }
            storage.values[index].outgoing.removeAll { candidate in
                guard candidate.destination == key else { return false }
                edgeValues[candidate] = nil
                return true
            }
        }
    }

    /// Returns every edge from one vertex to another, in insertion order.
    /// - Complexity: O(1 + min(out-degree of source, in-degree of destination)) on average.
    @inlinable
    public func edges(from source: Key, to destination: Key) -> [KeyedEdge<Key>] {
        let outgoing = outgoingEdges(of: source)
        if let incoming = shorterIncomingRow(to: destination, than: outgoing.count) {
            return incoming.filter { $0.source == source }
        }
        return outgoing.filter { $0.destination == destination }
    }

    // Both rows keep insertion order, including parallel edges. Avoid a second
    // dictionary lookup when the outgoing row is already short.
    @inlinable
    func shorterIncomingRow(to destination: Key, than count: Int) -> [KeyedEdge<Key>]? {
        guard count > 64 else { return nil }
        let incoming = incomingEdges(of: destination)
        return incoming.count < count ? incoming : nil
    }
}

// MARK: - Graph capabilities

extension KeyedGraph: Graph {
    /// Vertices are identified by the caller's keys.
    public typealias VertexDescriptor = Key
    /// Edges are identified by their endpoints and an identity that separates parallel edges.
    public typealias EdgeDescriptor = KeyedEdge<Key>
}

extension KeyedGraph: IncidenceGraph {
    /// Returns the edges leaving a vertex, or an empty array when the vertex is missing.
    @inlinable
    public func outgoingEdges(of vertex: Key) -> [KeyedEdge<Key>] {
        storage[vertex]?.outgoing ?? []
    }

    /// Returns the source key, or `nil` for a removed edge. The descriptor retains its original source.
    @inlinable
    public func source(of edge: KeyedEdge<Key>) -> Key? {
        contains(edge: edge) ? edge.source : nil
    }

    /// Returns the destination key, or `nil` for a removed edge. The descriptor retains its original destination.
    @inlinable
    public func destination(of edge: KeyedEdge<Key>) -> Key? {
        contains(edge: edge) ? edge.destination : nil
    }

    /// Returns the number of edges leaving a vertex.
    @inlinable
    public func outDegree(of vertex: Key) -> Int {
        storage[vertex]?.outgoing.count ?? 0
    }
}

extension KeyedGraph: BidirectionalGraph {
    /// Returns the edges entering a vertex, or an empty array when the vertex is missing.
    @inlinable
    public func incomingEdges(of vertex: Key) -> [KeyedEdge<Key>] {
        storage[vertex]?.incoming ?? []
    }

    /// Returns the number of edges entering a vertex.
    @inlinable
    public func inDegree(of vertex: Key) -> Int {
        storage[vertex]?.incoming.count ?? 0
    }
}

extension KeyedGraph: VertexListGraph {
    /// Returns the keys in insertion order.
    @inlinable
    public func vertices() -> UniqueElements<Key> {
        UniqueElements(storage.keys)
    }

    /// The number of vertices.
    @inlinable
    public var vertexCount: Int {
        storage.count
    }
}

extension KeyedGraph: EdgeListGraph {
    /// Returns every edge, grouped by source in vertex order.
    /// - Complexity: O(V + E).
    @inlinable
    public func edges() -> [KeyedEdge<Key>] {
        storage.values.flatMap(\.outgoing)
    }

    /// The number of edges.
    @inlinable
    public var edgeCount: Int {
        edgeValues.count
    }
}

extension KeyedGraph: AdjacencyGraph {}

extension KeyedGraph: EdgeMutableGraph where EdgeValue == Void {
    /// Adds an edge without a value between two existing vertices, alongside any edge that already connects them.
    ///
    /// A graph that stores nothing on its vertices either adds a missing endpoint instead.
    ///
    /// - Returns: The new edge, or `nil` when either vertex is missing.
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Key, to destination: Key) -> KeyedEdge<Key>? {
        addEdge(from: source, to: destination, value: ())
    }
}

extension KeyedGraph where VertexValue == Void, EdgeValue == Void {
    /// Adds an edge without a value, together with any endpoint the graph does not have yet.
    ///
    /// - Returns: The new edge.
    @discardableResult
    @inlinable
    public mutating func addEdge(from source: Key, to destination: Key) -> KeyedEdge<Key> {
        addEdge(from: source, to: destination, value: ())
    }
}

extension KeyedGraph: EdgeLookupGraph {
    /// Returns the earliest added edge between two vertices, or `nil` when none connects them.
    /// - Complexity: O(1 + min(out-degree of source, in-degree of destination)) on average.
    @inlinable
    public func edge(from source: Key, to destination: Key) -> KeyedEdge<Key>? {
        let outgoing = outgoingEdges(of: source)
        // A match near the front needs only the source lookup.
        let prefix = outgoing.prefix(8)
        if let match = prefix.first(where: { $0.destination == destination }) { return match }
        let remaining = outgoing.dropFirst(prefix.count)
        if let incoming = shorterIncomingRow(to: destination, than: remaining.count) {
            // Both rows follow insertion order. Older incoming edges cannot match.
            var low = 0
            if incoming.count > 64, let first = remaining.first {
                var high = incoming.count
                while low < high {
                    let mid = low + (high - low) / 2
                    if incoming[mid].id < first.id {
                        low = mid + 1
                    } else {
                        high = mid
                    }
                }
            }
            return incoming[low...].first { $0.source == source }
        }
        return remaining.first { $0.destination == destination }
    }
}

// MARK: - Coding

extension KeyedGraph {
    private enum CodingKeys: String, CodingKey { case vertices, edges }
    private enum VertexKeys: String, CodingKey { case key, value }
    private enum EdgeKeys: String, CodingKey { case source, destination, value }

    // `Void` cannot conform to `Codable`, and a type can have only one conditional conformance. So a graph without vertex values
    // is codable only if the vertex value is checked while coding rather than by the conformance.
    private static func encode(
        _ value: VertexValue,
        into entry: inout KeyedEncodingContainer<VertexKeys>
    ) throws {
        if VertexValue.self == Void.self { return }
        guard let type = VertexValue.self as? any Encodable.Type else {
            throw EncodingError.invalidValue(
                value,
                .init(codingPath: entry.codingPath, debugDescription: "Vertex values of type \(VertexValue.self) are not Encodable")
            )
        }
        func encode<Value: Encodable>(_: Value.Type) throws {
            guard let value = value as? Value else { preconditionFailure("A vertex value has its own type") }
            try entry.encode(value, forKey: .value)
        }
        try encode(type)
    }

    private static func decodeValue(from entry: KeyedDecodingContainer<VertexKeys>) throws -> VertexValue {
        if VertexValue.self == Void.self, let void = () as? VertexValue { return void }
        guard let type = VertexValue.self as? any Decodable.Type else {
            throw DecodingError.typeMismatch(
                VertexValue.self,
                .init(codingPath: entry.codingPath, debugDescription: "Vertex values of type \(VertexValue.self) are not Decodable")
            )
        }
        guard let value = try entry.decode(type, forKey: .value) as? VertexValue else {
            preconditionFailure("A decoded value has the requested type")
        }
        return value
    }
}

extension KeyedGraph: Encodable where Key: Encodable, EdgeValue: Encodable {
    /// Encodes live vertices and edges in insertion order, preserving both incoming and outgoing order on decoding.
    /// Decoded edges receive fresh descriptors. Sorting live edges by insertion takes O(E log E) time.
    ///
    /// A `Void` vertex value, as in a ``WeightedGraph``, is left out.
    ///
    /// - Throws: `EncodingError.invalidValue` for a vertex value of any other type that is not `Encodable`.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        var vertexList = container.nestedUnkeyedContainer(forKey: .vertices)
        for (key, vertex) in storage {
            var entry = vertexList.nestedContainer(keyedBy: VertexKeys.self)
            try entry.encode(key, forKey: .key)
            try Self.encode(vertex.value, into: &entry)
        }
        var edgeList = container.nestedUnkeyedContainer(forKey: .edges)
        for edge in edgeValues.keys.sorted(by: { $0.id < $1.id }) {
            var entry = edgeList.nestedContainer(keyedBy: EdgeKeys.self)
            try entry.encode(edge.source, forKey: .source)
            try entry.encode(edge.destination, forKey: .destination)
            try entry.encode(self[edge], forKey: .value)
        }
    }
}

extension KeyedGraph: Decodable where Key: Decodable, EdgeValue: Decodable {
    /// Decodes a graph, rejecting repeated keys and edges whose endpoints are missing.
    ///
    /// - Throws: `DecodingError.typeMismatch` when the vertex value is neither `Void` nor `Decodable`.
    public init(from decoder: any Decoder) throws {
        self.init()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        var vertexList = try container.nestedUnkeyedContainer(forKey: .vertices)
        while !vertexList.isAtEnd {
            let entry = try vertexList.nestedContainer(keyedBy: VertexKeys.self)
            let key = try entry.decode(Key.self, forKey: .key)
            guard !contains(vertex: key) else {
                throw DecodingError.dataCorruptedError(forKey: .key, in: entry, debugDescription: "Repeated vertex key \(key)")
            }
            storage[key] = Vertex(value: try Self.decodeValue(from: entry))
        }
        var edgeList = try container.nestedUnkeyedContainer(forKey: .edges)
        while !edgeList.isAtEnd {
            let entry = try edgeList.nestedContainer(keyedBy: EdgeKeys.self)
            let source = try entry.decode(Key.self, forKey: .source)
            let destination = try entry.decode(Key.self, forKey: .destination)
            let value = try entry.decode(EdgeValue.self, forKey: .value)
            guard contains(vertex: source), contains(vertex: destination) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .source,
                    in: entry,
                    debugDescription: "The edge from \(source) to \(destination) references a missing vertex"
                )
            }
            addEdge(from: source, to: destination, value: value)
        }
    }
}
