import OrderedCollections

/// A keyed graph that you can edit, and that never has a cycle.
///
/// Use it for tasks that wait for each other, modules that import each other, or cells with formulas. It works like a
/// ``KeyedGraph``, except that adding an edge can fail:
///
/// ```swift
/// var plan = AcyclicGraph<String, Task, Void>()
/// plan["Design"] = Task(days: 3)
/// plan["Build"] = Task(days: 5)
/// try plan.addEdge(from: "Design", to: "Build")
///
/// do {
///     try plan.addEdge(from: "Build", to: "Design")
/// } catch {
///     print(error)  // The graph would have a cycle: Build → Design → Build
/// }
/// ```
///
/// An edge that is refused changes nothing. Call ``canAddEdge(from:to:)`` to find out in advance, for example while someone drags an
/// arrow from one task to another.
///
/// The graph keeps a ``topologicalOrder`` up to date with every edit. Algorithms for a ``TopologicallyOrderedGraph`` run on it directly, so
/// you do not need `acyclicView()`.
///
/// - Complexity: Adding a vertex or an edge that agrees with the order takes constant time on average. Another edge moves some vertices.
///   Adding m edges one by one takes O(m √m log m) time in the worst case, and far less for most graphs. Removing works as in a ``KeyedGraph``.
public struct AcyclicGraph<Key: Hashable & Sendable, VertexValue, EdgeValue> {
    @usableFromInline var base: KeyedGraph<Key, VertexValue, EdgeValue>
    // Has a slot for each vertex, at the index of the vertex in the base.
    @usableFromInline var order: SlotOrder

    /// Creates an empty graph.
    @inlinable
    public init() {
        base = .init()
        order = SlotOrder()
    }

    /// Creates a graph with one vertex per value and no edges.
    ///
    /// - Parameters:
    ///   - values: The values to store, in vertex order.
    ///   - key: Returns the key that identifies a value. A later value replaces an earlier one with the same key.
    @inlinable
    public init(vertices values: some Sequence<VertexValue>, key: (VertexValue) throws -> Key) rethrows {
        base = try .init(vertices: values, key: key)
        order = SlotOrder(Array(0 ..< base.vertexCount))
    }

    /// Takes over the vertices and edges of a graph that has no cycle.
    ///
    /// Edge descriptors stay valid. To load many edges, collect them in a ``KeyedGraph`` first. This initializer checks them all at once.
    ///
    /// - Parameter graph: The graph to check and copy.
    /// - Throws: ``AcyclicGraphError/cycle(_:)`` with one of the cycles, if there is any.
    /// - Complexity: O(V + E).
    @inlinable
    public init(_ graph: KeyedGraph<Key, VertexValue, EdgeValue>) throws {
        // Take away vertices without incoming edges until none is left (Kahn).
        let rows = graph.storage.values
        var incoming = rows.map(\.incoming.count)
        var slots = incoming.indices.filter { incoming[$0] == 0 }
        var position = 0
        while position < slots.count {
            for edge in rows[slots[position]].outgoing {
                let next = graph.slot(of: edge.destination)
                incoming[next] -= 1
                if incoming[next] == 0 { slots.append(next) }
            }
            position += 1
        }
        if let start = incoming.firstIndex(where: { $0 > 0 }) {
            // Each vertex that is left has a predecessor that is left. Going back from one to the next leads into a cycle.
            var (slot, visited) = (start, Set<Int>())
            var step: KeyedEdge<Key>?
            while visited.insert(slot).inserted, let edge = rows[slot].incoming.first(where: { incoming[graph.slot(of: $0.source)] > 0 }) {
                slot = graph.slot(of: edge.source)
                step = edge
            }
            // The last step returned to a vertex from before.
            guard let step else { preconditionFailure("A vertex with incoming edges has a predecessor") }
            throw AcyclicGraphError.cycle(graph.cycle(from: step.source, to: step.destination))
        }
        base = graph
        order = SlotOrder(slots)
    }
}

extension KeyedGraph {
    /// Creates an ordinary graph with the vertices and edges of an acyclic one. Edge descriptors stay valid.
    @inlinable
    public init(_ graph: AcyclicGraph<Key, VertexValue, EdgeValue>) where Key: Sendable { self = graph.base }

    /// The index of a vertex that is an endpoint of an edge in the graph.
    @inlinable
    func slot(of key: Key) -> Int {
        guard let slot = storage.index(forKey: key) else { preconditionFailure("Missing endpoint for a stored edge") }
        return slot
    }

    /// The cycle that an edge closes, starting and ending at its source. There is a path from the destination back to the source.
    @inlinable
    func cycle(from source: Key, to destination: Key) -> [Key] {
        [source] + (shortestPath(from: destination, to: source)?.vertices ?? [source])
    }
}

/// The reason why an ``AcyclicGraph`` refuses an edge.
public enum AcyclicGraphError<Key: Hashable & Sendable>: Error, Hashable {
    /// The edge would close a cycle.
    ///
    /// The keys follow a shortest cycle with this edge, starting and ending at its source. For an edge from Build to Design, they are
    /// Build, Design, Build if Build already depends on Design.
    case cycle([Key])
    /// The graph has no vertex with this key.
    case missingVertex(Key)
}

extension AcyclicGraphError: CustomStringConvertible {
    public var description: String {
        switch self {
            case .cycle(let keys): "The graph would have a cycle: \(keys.map { "\($0)" }.joined(separator: " → "))"
            case .missingVertex(let key): "The graph has no vertex \(key)"
        }
    }
}

extension AcyclicGraph: Sendable where VertexValue: Sendable, EdgeValue: Sendable {}

// MARK: - Values

extension AcyclicGraph {
    /// The value stored for a key, or `nil` when the graph has no such vertex.
    ///
    /// Assigning a value adds the vertex or replaces its value and keeps its edges.
    /// Assigning `nil` removes the vertex together with every edge that touches it.
    @inlinable
    public subscript(key: Key) -> VertexValue? {
        get { base[key] }
        set {
            guard newValue != nil else { return remove(vertex: key) }
            base[key] = newValue
            if base.vertexCount > order.count { order.append() }
        }
    }

    /// The value stored on an edge.
    ///
    /// - Precondition: The edge belongs to the graph. Use ``contains(edge:)`` for a descriptor whose edge may have been removed.
    public subscript(edge: KeyedEdge<Key>) -> EdgeValue {
        @inlinable get { base[edge] }
        @inlinable set { base[edge] = newValue }
        _modify { yield &base[edge] }
    }

    /// The value of the edge from one vertex to another, or `nil` when none connects them.
    ///
    /// Among parallel edges, this reads the value of the earliest one.
    /// Use ``addEdge(from:to:value:)`` to add an edge, because that can fail.
    @inlinable
    public subscript(from source: Key, to destination: Key) -> EdgeValue? { base[from: source, to: destination] }

    /// Returns whether the graph has a vertex with the given key.
    @inlinable
    public func contains(vertex key: Key) -> Bool { base.contains(vertex: key) }

    /// Returns whether the edge is still in the graph.
    @inlinable
    public func contains(edge: KeyedEdge<Key>) -> Bool { base.contains(edge: edge) }
}

// MARK: - Structure

extension AcyclicGraph {
    /// Returns whether an edge can be added without closing a cycle.
    ///
    /// The result is false if a vertex is missing, unless the graph has no vertex values and adds it with the edge.
    ///
    /// To mark every vertex that an arrow from `source` must not point to, look for `source` and everything that leads to it:
    /// `graph.reversed().reachableVertices(from: source)`.
    @inlinable
    public func canAddEdge(from source: Key, to destination: Key) -> Bool {
        guard source != destination else { return false }
        guard let start = base.storage.index(forKey: source), let end = base.storage.index(forKey: destination) else {
            return VertexValue.self == Void.self
        }
        return change(from: start, to: end) != nil
    }

    #if compiler(>=6.0)
        /// Adds an edge between two vertices, alongside any edge that already connects them.
        ///
        /// If the graph has no vertex values, this adds missing endpoints, too. An edge that is refused changes nothing.
        ///
        /// - Parameters:
        ///   - source: The vertex the edge leaves.
        ///   - destination: The vertex the edge enters.
        ///   - value: The value to store on the edge.
        /// - Returns: The new edge.
        /// - Throws: ``AcyclicGraphError/cycle(_:)`` if there is a path from the destination to the source, or
        ///   ``AcyclicGraphError/missingVertex(_:)``.
        @discardableResult
        @inlinable
        public mutating func addEdge(from source: Key, to destination: Key, value: EdgeValue) throws(AcyclicGraphError<Key>) -> KeyedEdge<Key> {
            switch insertEdge(from: source, to: destination, value: value) {
                case .success(let edge): return edge
                case .failure(let error): throw error
            }
        }

        /// Adds an edge without a value between two vertices.
        ///
        /// If the graph has no vertex values, this adds missing endpoints, too. An edge that is refused changes nothing.
        ///
        /// - Parameters:
        ///   - source: The vertex the edge leaves.
        ///   - destination: The vertex the edge enters.
        /// - Returns: The new edge.
        /// - Throws: ``AcyclicGraphError/cycle(_:)`` if there is a path from the destination to the source, or
        ///   ``AcyclicGraphError/missingVertex(_:)``.
        @discardableResult
        @inlinable
        public mutating func addEdge(from source: Key, to destination: Key) throws(AcyclicGraphError<Key>) -> KeyedEdge<Key> where EdgeValue == Void {
            try addEdge(from: source, to: destination, value: ())
        }
    #else
        /// Adds an edge between two vertices, alongside any edge that already connects them.
        ///
        /// If the graph has no vertex values, this adds missing endpoints, too. An edge that is refused changes nothing.
        ///
        /// - Parameters:
        ///   - source: The vertex the edge leaves.
        ///   - destination: The vertex the edge enters.
        ///   - value: The value to store on the edge.
        /// - Returns: The new edge.
        /// - Throws: ``AcyclicGraphError/cycle(_:)`` if there is a path from the destination to the source, or
        ///   ``AcyclicGraphError/missingVertex(_:)``.
        @discardableResult
        @inlinable
        public mutating func addEdge(from source: Key, to destination: Key, value: EdgeValue) throws -> KeyedEdge<Key> {
            try insertEdge(from: source, to: destination, value: value).get()
        }

        /// Adds an edge without a value between two vertices.
        ///
        /// If the graph has no vertex values, this adds missing endpoints, too. An edge that is refused changes nothing.
        ///
        /// - Parameters:
        ///   - source: The vertex the edge leaves.
        ///   - destination: The vertex the edge enters.
        /// - Returns: The new edge.
        /// - Throws: ``AcyclicGraphError/cycle(_:)`` if there is a path from the destination to the source, or
        ///   ``AcyclicGraphError/missingVertex(_:)``.
        @discardableResult
        @inlinable
        public mutating func addEdge(from source: Key, to destination: Key) throws -> KeyedEdge<Key> where EdgeValue == Void {
            try addEdge(from: source, to: destination, value: ())
        }
    #endif

    @inlinable
    mutating func insertEdge(from source: Key, to destination: Key, value: EdgeValue) -> Result<KeyedEdge<Key>, AcyclicGraphError<Key>> {
        let (start, end): (Int, Int)
        if VertexValue.self == Void.self, let void = () as? VertexValue {
            guard source != destination else { return .failure(.cycle([source, source])) }
            start = slot(of: source, addingWith: void)
            end = slot(of: destination, addingWith: void)
        } else {
            guard let first = base.storage.index(forKey: source) else { return .failure(.missingVertex(source)) }
            guard let second = base.storage.index(forKey: destination) else { return .failure(.missingVertex(destination)) }
            (start, end) = (first, second)
        }
        guard let change = change(from: start, to: end) else { return .failure(.cycle(base.cycle(from: source, to: destination))) }
        change.apply(to: &order)
        return .success(base.appendEdge(from: source, at: start, to: destination, at: end, value: value))
    }

    // A new vertex has no edges, so the edge that brings it cannot close a cycle.
    @inlinable
    mutating func slot(of key: Key, addingWith value: VertexValue) -> Int {
        let slot = base.index(of: key, addingWith: value)
        if slot == order.count { order.append() }
        return slot
    }

    /// Finds out which vertices have to move so that an edge points forward, or returns nil if it would close a cycle.
    ///
    /// Two searches take turns: one follows edges from the destination, and one goes back from the source. They stop as soon as the first has
    /// passed the second in the order, because they cannot meet anymore. This limits the work over all edges to O(m √m) steps
    /// (Haeupler and others, "Incremental Cycle Detection, Topological Ordering, and Strong Component Maintenance").
    @inlinable
    func change(from source: Int, to destination: Int) -> OrderChange? {
        guard source != destination else { return nil }
        guard order.isBefore(destination, source) else { return OrderChange() }
        let rows = base.storage.values
        var ahead = OrderSearch(from: destination, in: order, edgeCount: rows[destination].outgoing.count, isBackward: false)
        var behind = OrderSearch(from: source, in: order, edgeCount: rows[source].incoming.count, isBackward: true)
        while let first = ahead.current, let last = behind.current, order.isBefore(first.slot, last.slot) {
            let next = base.slot(of: rows[first.slot].outgoing[first.edge].destination)
            if behind.visited.contains(next) { return nil }
            ahead.visit(next, in: order, edgeCount: rows[next].outgoing.count)
            let previous = base.slot(of: rows[last.slot].incoming[last.edge].source)
            if ahead.visited.contains(previous) { return nil }
            behind.visit(previous, in: order, edgeCount: rows[previous].incoming.count)
        }
        return OrderChange(ahead: ahead, behind: behind, source: source, in: order)
    }

    /// Removes an edge and its value. An edge that is not in the graph is ignored.
    @inlinable
    public mutating func remove(edge: KeyedEdge<Key>) { base.remove(edge: edge) }

    /// Removes a vertex, its value, and every edge that touches it. A key that is not in the graph is ignored.
    @inlinable
    public mutating func remove(vertex key: Key) {
        guard let slot = base.storage.index(forKey: key) else { return }
        base.remove(vertex: key)
        order.remove(slot)
    }

    /// Returns every edge from one vertex to another, in insertion order.
    @inlinable
    public func edges(from source: Key, to destination: Key) -> [KeyedEdge<Key>] { base.edges(from: source, to: destination) }
}

// MARK: - Lists of edges

extension AcyclicGraph where VertexValue == Void {
    /// Creates a graph from edges with values. Endpoints that are not in the list of vertices follow in the order of the edges.
    ///
    /// - Parameters:
    ///   - vertices: The first vertices, for example those without edges.
    ///   - edges: The source, destination and value of each edge.
    /// - Throws: ``AcyclicGraphError/cycle(_:)`` with one of the cycles, if there is any.
    @inlinable
    public init(vertices: [Key] = [], edges: some Sequence<(Key, Key, EdgeValue)>) throws {
        try self.init(KeyedGraph(vertices: vertices, edges: edges))
    }
}

extension AcyclicGraph where VertexValue == Void, EdgeValue == Void {
    /// Creates a graph from pairs. Endpoints that are not in the list of vertices follow in the order of the edges.
    ///
    /// ```swift
    /// let modules = try AcyclicGraph(edges: [("Core", "UI"), ("UI", "App")])
    /// ```
    ///
    /// - Parameters:
    ///   - vertices: The first vertices, for example those without edges.
    ///   - edges: The source and destination of each edge.
    /// - Throws: ``AcyclicGraphError/cycle(_:)`` with one of the cycles, if there is any.
    @inlinable
    public init(vertices: [Key] = [], edges: some Sequence<(Key, Key)>) throws {
        try self.init(vertices: vertices, edges: edges.lazy.map { ($0, $1, ()) })
    }
}

// MARK: - Graph capabilities

extension AcyclicGraph: TopologicallyOrderedGraph {
    /// Vertices are identified by the caller's keys.
    public typealias VertexDescriptor = Key
    /// Edges are identified by their endpoints and an identity that separates parallel edges.
    public typealias EdgeDescriptor = KeyedEdge<Key>

    /// The vertices in an order in which every edge points forward.
    ///
    /// Adding an edge moves only vertices that are in its way. The others keep their order, so a list on the screen stays calm.
    @inlinable
    public var topologicalOrder: TopologicalOrder { TopologicalOrder(keys: base.vertices(), order: order) }

    /// The vertices of an ``AcyclicGraph`` in topological order.
    public struct TopologicalOrder: BidirectionalCollection {
        /// A position in the order.
        public struct Index: Hashable, Comparable, Sendable {
            @usableFromInline let base: SlotOrder.Index

            @usableFromInline
            init(base: SlotOrder.Index) { self.base = base }

            @inlinable
            public static func < (lhs: Self, rhs: Self) -> Bool { lhs.base < rhs.base }
        }

        @usableFromInline let keys: OrderedSet<Key>
        @usableFromInline let order: SlotOrder

        @usableFromInline
        init(keys: OrderedSet<Key>, order: SlotOrder) {
            self.keys = keys
            self.order = order
        }

        @inlinable public var startIndex: Index { Index(base: order.startIndex) }
        @inlinable public var endIndex: Index { Index(base: order.endIndex) }
        @inlinable public var count: Int { order.count }

        @inlinable
        public func index(after index: Index) -> Index { Index(base: order.index(after: index.base)) }

        @inlinable
        public func index(before index: Index) -> Index { Index(base: order.index(before: index.base)) }

        @inlinable
        public subscript(index: Index) -> Key { keys[order[index.base]] }
    }

    /// Returns the keys in insertion order.
    @inlinable
    public func vertices() -> OrderedSet<Key> { base.vertices() }

    /// The number of vertices.
    @inlinable
    public var vertexCount: Int { base.vertexCount }

    /// Returns the edges leaving a vertex, or an empty array when the vertex is missing.
    @inlinable
    public func outgoingEdges(of vertex: Key) -> [KeyedEdge<Key>] { base.outgoingEdges(of: vertex) }

    /// Returns the number of edges leaving a vertex.
    @inlinable
    public func outDegree(of vertex: Key) -> Int { base.outDegree(of: vertex) }

    /// Returns the source key, or `nil` for a removed edge. The descriptor retains its original source.
    @inlinable
    public func source(of edge: KeyedEdge<Key>) -> Key? { base.source(of: edge) }

    /// Returns the destination key, or `nil` for a removed edge. The descriptor retains its original destination.
    @inlinable
    public func destination(of edge: KeyedEdge<Key>) -> Key? { base.destination(of: edge) }
}

extension AcyclicGraph: BidirectionalGraph {
    /// Returns the edges entering a vertex, or an empty array when the vertex is missing.
    @inlinable
    public func incomingEdges(of vertex: Key) -> [KeyedEdge<Key>] { base.incomingEdges(of: vertex) }

    /// Returns the number of edges entering a vertex.
    @inlinable
    public func inDegree(of vertex: Key) -> Int { base.inDegree(of: vertex) }
}

extension AcyclicGraph: EdgeListGraph {
    /// Returns every edge, grouped by source in vertex order.
    @inlinable
    public func edges() -> [KeyedEdge<Key>] { base.edges() }

    /// The number of edges.
    @inlinable
    public var edgeCount: Int { base.edgeCount }
}

extension AcyclicGraph: AdjacencyGraph {}

extension AcyclicGraph: EdgeLookupGraph {
    /// Returns the earliest added edge between two vertices, or `nil` when none connects them.
    @inlinable
    public func edge(from source: Key, to destination: Key) -> KeyedEdge<Key>? { base.edge(from: source, to: destination) }
}

extension AcyclicGraph: EdgeValuedGraph {
    public typealias Payload = EdgeValue
}

extension AcyclicGraph: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`. Edge values are in parentheses unless they are `Void`.
    public var description: String { base.description }
}

// MARK: - Coding

extension AcyclicGraph: Encodable where Key: Encodable, EdgeValue: Encodable {
    /// Encodes the graph in the format of a ``KeyedGraph``.
    ///
    /// - Throws: `EncodingError.invalidValue` for a vertex value that is neither `Void` nor `Encodable`.
    public func encode(to encoder: any Encoder) throws { try base.encode(to: encoder) }
}

extension AcyclicGraph: Decodable where Key: Decodable, EdgeValue: Decodable {
    /// Decodes a graph that was saved as an ``AcyclicGraph`` or a ``KeyedGraph``.
    ///
    /// - Throws: `DecodingError.dataCorrupted` if the graph has a cycle, and the errors of ``KeyedGraph``.
    public init(from decoder: any Decoder) throws {
        let graph = try KeyedGraph<Key, VertexValue, EdgeValue>(from: decoder)
        do {
            try self.init(graph)
        } catch let error as AcyclicGraphError<Key> {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: error.description, underlyingError: error))
        }
    }
}

// MARK: - Storage

// The rows are the ones of the keyed graph, so algorithms can treat them the same.
extension AcyclicGraph: RepeatableOutgoingRows {}
extension AcyclicGraph: RepeatableIncidenceRows {}
extension AcyclicGraph: IndependentListCounts {}
extension AcyclicGraph: StoredIncidences {}
extension AcyclicGraph: DirectedEdgeStorage {}
