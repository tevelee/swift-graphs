import OrderedCollections

/// The changes that turn one graph into another.
///
/// Create it by calling `difference(from:)` on a ``KeyedGraph``, ``WeightedGraph`` or ``InlineGraph``. Print it to see all changes, one
/// per line.
///
/// ```swift
/// print(new.difference(from: old))
/// // - Legacy
/// // - App → Legacy: 1
/// // ~ App → Core: 3 → 5
/// ```
public struct GraphDifference<Key: Hashable, VertexValue, EdgeValue> {
    /// What happened to a vertex or an edge.
    public enum Kind: Hashable, Sendable {
        /// Only the new graph has it.
        case added
        /// Only the old graph has it.
        case removed
        /// Both graphs have it, with different values.
        case changed
    }

    /// A vertex that was added or removed, or has another value.
    public struct VertexChange {
        /// The key of the vertex.
        public let key: Key
        /// The value in the old graph, or nil if the vertex was added.
        public let old: VertexValue?
        /// The value in the new graph, or nil if the vertex was removed.
        public let new: VertexValue?

        /// What happened to the vertex.
        public var kind: Kind { GraphDifference.kind(old, new) }

        @usableFromInline
        init(key: Key, old: VertexValue?, new: VertexValue?) {
            self.key = key
            self.old = old
            self.new = new
        }
    }

    /// An edge that was added or removed, or has another value.
    public struct EdgeChange {
        /// The key of the vertex the edge leaves.
        public let source: Key
        /// The key of the vertex the edge enters.
        public let destination: Key
        /// The value in the old graph, or nil if the edge was added.
        public let old: EdgeValue?
        /// The value in the new graph, or nil if the edge was removed.
        public let new: EdgeValue?

        /// What happened to the edge.
        public var kind: Kind { GraphDifference.kind(old, new) }

        @usableFromInline
        init(source: Key, destination: Key, old: EdgeValue?, new: EdgeValue?) {
            self.source = source
            self.destination = destination
            self.old = old
            self.new = new
        }
    }

    /// The changes to vertices. Removed vertices come first, in the order of the old graph. The others follow the new graph.
    public let vertices: [VertexChange]

    /// The changes to edges, including those of added and removed vertices. Removed edges come first, in the order of the old graph.
    /// The others follow the new graph.
    public let edges: [EdgeChange]

    /// Whether both graphs have the same vertices, edges and values.
    public var isEmpty: Bool { vertices.isEmpty && edges.isEmpty }

    /// The changes that turn the new graph back into the old one.
    public var reversed: Self {
        Self(
            vertices: vertices.map { VertexChange(key: $0.key, old: $0.new, new: $0.old) },
            edges: edges.map { EdgeChange(source: $0.source, destination: $0.destination, old: $0.new, new: $0.old) }
        )
    }

    @usableFromInline
    init(vertices: [VertexChange], edges: [EdgeChange]) {
        self.vertices = vertices.filter { $0.new == nil } + vertices.filter { $0.new != nil }
        self.edges = edges.filter { $0.new == nil } + edges.filter { $0.new != nil }
    }

    private static func kind<Value>(_ old: Value?, _ new: Value?) -> Kind {
        old == nil ? .added : new == nil ? .removed : .changed
    }
}

extension GraphDifference: Sendable where Key: Sendable, VertexValue: Sendable, EdgeValue: Sendable {}
extension GraphDifference.VertexChange: Sendable where Key: Sendable, VertexValue: Sendable {}
extension GraphDifference.EdgeChange: Sendable where Key: Sendable, EdgeValue: Sendable {}

extension GraphDifference: CustomStringConvertible {
    /// One line per change. A plus sign marks an addition, a minus sign a removal and a tilde a new value.
    public var description: String {
        let lines = vertices.map { Self.line("\($0.key)", $0.old, $0.new) } + edges.map { Self.line("\($0.source) → \($0.destination)", $0.old, $0.new) }
        return lines.isEmpty ? "No changes" : lines.joined(separator: "\n")
    }

    private static func line<Value>(_ name: String, _ old: Value?, _ new: Value?) -> String {
        let values = Value.self == Void.self ? "" : ": " + [old, new].compactMap { $0.map { "\($0)" } }.joined(separator: " → ")
        switch kind(old, new) {
            case .added: return "+ " + name + values
            case .removed: return "- " + name + values
            case .changed: return "~ " + name + values
        }
    }
}

// MARK: - Comparing

extension KeyedGraph where VertexValue: Equatable, EdgeValue: Equatable {
    /// Lists what changed since an older version of this graph.
    ///
    /// Use it to review changes to a dependency graph, to send only the changes to a server, or to undo them.
    ///
    /// ```swift
    /// let changes = new.difference(from: old)
    /// for edge in changes.edges where edge.kind == .added { print("New dependency on", edge.destination) }
    /// ```
    ///
    /// Keys identify the vertices. The order of vertices and edges does not matter. Of several parallel edges, those with equal values
    /// stay, and the others count as changed.
    ///
    /// - Complexity: Expected O(V + E), plus the square of the number of parallel edges between any two vertices.
    @inlinable
    public func difference(from old: Self) -> GraphDifference<Key, VertexValue, EdgeValue> {
        difference(from: old, vertexValues: ==, edgeValues: ==)
    }

    /// Applies changes to this graph, like a patch.
    ///
    /// The graph does not have to be the one that the changes were computed from, as long as they fit.
    ///
    /// - Returns: The changed graph. The result is nil if a vertex or an edge to remove or change is missing or has another value, a
    ///   vertex to add exists, or a vertex to remove has further edges.
    @inlinable
    public func applying(_ difference: GraphDifference<Key, VertexValue, EdgeValue>) -> Self? {
        applying(difference, vertexValues: ==, edgeValues: ==)
    }
}

// `Void` cannot conform to `Equatable`, so graphs without values need their own versions.
extension KeyedGraph where VertexValue == Void, EdgeValue: Equatable {
    /// Lists what changed since an older version of this graph.
    ///
    /// ```swift
    /// let changes = new.difference(from: old)
    /// for edge in changes.edges where edge.kind == .added { print("New road to", edge.destination) }
    /// ```
    ///
    /// Keys identify the vertices. The order of vertices and edges does not matter. Of several parallel edges, those with equal values
    /// stay, and the others count as changed.
    ///
    /// - Complexity: Expected O(V + E), plus the square of the number of parallel edges between any two vertices.
    @inlinable
    public func difference(from old: Self) -> GraphDifference<Key, VertexValue, EdgeValue> {
        difference(from: old, vertexValues: { _, _ in true }, edgeValues: ==)
    }

    /// Applies changes to this graph, like a patch.
    ///
    /// The graph does not have to be the one that the changes were computed from, as long as they fit.
    ///
    /// - Returns: The changed graph. The result is nil if a vertex or an edge to remove or change is missing or has another value, a
    ///   vertex to add exists, or a vertex to remove has further edges.
    @inlinable
    public func applying(_ difference: GraphDifference<Key, VertexValue, EdgeValue>) -> Self? {
        applying(difference, vertexValues: { _, _ in true }, edgeValues: ==)
    }
}

extension KeyedGraph where VertexValue: Equatable, EdgeValue == Void {
    /// Lists what changed since an older version of this graph.
    ///
    /// Keys identify the vertices. The order of vertices and edges does not matter. Parallel edges count separately.
    ///
    /// - Complexity: Expected O(V + E), plus the square of the number of parallel edges between any two vertices.
    @inlinable
    public func difference(from old: Self) -> GraphDifference<Key, VertexValue, EdgeValue> {
        difference(from: old, vertexValues: ==, edgeValues: { _, _ in true })
    }

    /// Applies changes to this graph, like a patch.
    ///
    /// - Returns: The changed graph. The result is nil if a vertex or an edge to remove or change is missing or has another value, a
    ///   vertex to add exists, or a vertex to remove has further edges.
    @inlinable
    public func applying(_ difference: GraphDifference<Key, VertexValue, EdgeValue>) -> Self? {
        applying(difference, vertexValues: ==, edgeValues: { _, _ in true })
    }
}

extension InlineGraph where Edge == SimpleEdge<Vertex> {
    /// Lists the vertices and edges that were added or removed since an older version of this graph.
    ///
    /// The order of vertices and edges does not matter. Repeated edges count separately.
    ///
    /// - Complexity: Expected O(V + E), plus the square of the number of repetitions of any edge.
    @inlinable
    public func difference(from old: Self) -> GraphDifference<Vertex, Void, Void> {
        keyed().difference(from: old.keyed(), vertexValues: { _, _ in true }, edgeValues: { _, _ in true })
    }

    /// Applies changes to this graph, like a patch.
    ///
    /// - Returns: The changed graph. The result is nil if a vertex or an edge to remove is missing, a vertex to add exists, or a vertex to
    ///   remove has further edges.
    @inlinable
    public func applying(_ difference: GraphDifference<Vertex, Void, Void>) -> Self? {
        keyed().applying(difference, vertexValues: { _, _ in true }, edgeValues: { _, _ in true }).map { graph in
            Self(vertices: graph.vertices(), edges: graph.edges().map { SimpleEdge(source: $0.source, destination: $0.destination) })
        }
    }

    @inlinable
    func keyed() -> KeyedGraph<Vertex, Void, Void> {
        var graph = KeyedGraph<Vertex, Void, Void>()
        for vertex in vertices() { graph[vertex] = () }
        for edge in edges() { graph.addEdge(from: edge.source, to: edge.destination, value: ()) }
        return graph
    }
}

extension KeyedGraph {
    @inlinable
    func difference(
        from old: Self,
        vertexValues areEqualVertices: (VertexValue, VertexValue) -> Bool,
        edgeValues areEqualEdges: (EdgeValue, EdgeValue) -> Bool
    ) -> GraphDifference<Key, VertexValue, EdgeValue> {
        var vertices: [GraphDifference<Key, VertexValue, EdgeValue>.VertexChange] = []
        var edges: [GraphDifference<Key, VertexValue, EdgeValue>.EdgeChange] = []
        for (key, vertex) in old.storage where storage[key] == nil {
            vertices.append(.init(key: key, old: vertex.value, new: nil))
            for edge in vertex.outgoing { edges.append(.init(source: key, destination: edge.destination, old: old[edge], new: nil)) }
        }
        for (key, vertex) in storage {
            let former = old.storage[key]
            if former.map({ !areEqualVertices($0.value, vertex.value) }) ?? true {
                vertices.append(.init(key: key, old: former?.value, new: vertex.value))
            }
            // Edges with equal values stay. What is left between the same vertices changes, in order.
            var left = Dictionary(grouping: former?.outgoing ?? [], by: \.destination)
            let unmatched = vertex.outgoing.filter { edge in
                guard let index = left[edge.destination]?.firstIndex(where: { areEqualEdges(old[$0], self[edge]) }) else { return true }
                left[edge.destination]?.remove(at: index)
                return false
            }
            for edge in unmatched {
                let match = left[edge.destination].flatMap { $0.isEmpty ? nil : $0[0] }
                if match != nil { left[edge.destination]?.removeFirst() }
                edges.append(.init(source: key, destination: edge.destination, old: match.map { old[$0] }, new: self[edge]))
            }
            for edge in former?.outgoing ?? [] where left[edge.destination]?.contains(edge) == true {
                edges.append(.init(source: key, destination: edge.destination, old: old[edge], new: nil))
            }
        }
        return GraphDifference(vertices: vertices, edges: edges)
    }

    @inlinable
    func applying(
        _ difference: GraphDifference<Key, VertexValue, EdgeValue>,
        vertexValues areEqualVertices: (VertexValue, VertexValue) -> Bool,
        edgeValues areEqualEdges: (EdgeValue, EdgeValue) -> Bool
    ) -> Self? {
        var graph = self
        // Find all edges in this graph first. An edge that one change adds or alters is not a match for the next change.
        var used: Set<KeyedEdge<Key>> = []
        for change in difference.edges {
            guard let old = change.old else { continue }
            guard let edge = edges(from: change.source, to: change.destination).first(where: { !used.contains($0) && areEqualEdges(self[$0], old) })
            else { return nil }
            used.insert(edge)
            if let new = change.new { graph[edge] = new } else { graph.remove(edge: edge) }
        }
        for change in difference.vertices {
            if let old = change.old {
                guard let value = self[change.key], areEqualVertices(value, old) else { return nil }
            } else if contains(vertex: change.key) {
                return nil
            }
            if change.new == nil {
                guard graph.outDegree(of: change.key) == 0, graph.inDegree(of: change.key) == 0 else { return nil }
                graph.remove(vertex: change.key)
            } else {
                graph[change.key] = change.new
            }
        }
        for change in difference.edges where change.old == nil {
            guard let new = change.new, graph.contains(vertex: change.source), graph.contains(vertex: change.destination) else { return nil }
            graph.addEdge(from: change.source, to: change.destination, value: new)
        }
        return graph
    }
}
