import OrderedCollections

extension KeyedGraph {
    /// Removes every edge that matches a condition, together with its value.
    ///
    /// ```swift
    /// roads.removeEdges { _, distance in distance > 450 }
    /// ```
    ///
    /// The vertices stay, and the remaining edges keep their descriptors and order.
    /// If the condition throws, the graph does not change.
    ///
    /// - Parameter shouldRemove: Receives each edge and its value, and returns whether to remove the edge.
    /// - Complexity: O(V + E).
    @inlinable
    public mutating func removeEdges(where shouldRemove: (KeyedEdge<Key>, EdgeValue) throws -> Bool) rethrows {
        let removed = try edges().filter { try shouldRemove($0, self[$0]) }
        removeEdges(removed)
    }

    @inlinable
    mutating func removeEdges(_ removed: [KeyedEdge<Key>]) {
        for edge in removed { edgeValues[edge] = nil }
        for source in Set(removed.lazy.map(\.source)) {
            storage[source]?.outgoing.removeAll { edgeValues[$0] == nil }
        }
        for destination in Set(removed.lazy.map(\.destination)) {
            storage[destination]?.incoming.removeAll { edgeValues[$0] == nil }
        }
    }

    /// Removes every vertex that matches a condition, together with its value and the edges that touch it.
    ///
    /// ```swift
    /// modules.removeVertices { _, module in module.isDeprecated }
    /// ```
    ///
    /// The remaining vertices and edges keep their order. If the condition throws, the graph does not change.
    ///
    /// - Parameter shouldRemove: Receives each key and its value, and returns whether to remove the vertex.
    /// - Complexity: O(V + E).
    @inlinable
    public mutating func removeVertices(where shouldRemove: (Key, VertexValue) throws -> Bool) rethrows {
        var removed: Set<Key> = []
        for (key, vertex) in storage where try shouldRemove(key, vertex.value) { removed.insert(key) }
        removeVertices(removed)
    }

    @inlinable
    mutating func removeVertices(_ removed: Set<Key>) {
        guard !removed.isEmpty else { return }
        removeEdges { edge, _ in removed.contains(edge.source) || removed.contains(edge.destination) }
        storage.removeAll { removed.contains($0.key) }
    }
}

extension KeyedGraph where EdgeValue == NoValue {
    /// Removes every edge whose descriptor matches the condition.
    ///
    /// ```swift
    /// modules.removeEdges { $0.source == $0.destination }
    /// ```
    ///
    /// The vertices stay, and retained edges keep their descriptors and order.
    /// If the condition throws, the graph does not change.
    /// - Complexity: O(V + E).
    @inlinable
    public mutating func removeEdges(where shouldRemove: (KeyedEdge<Key>) throws -> Bool) rethrows {
        let removed = try edges().filter(shouldRemove)
        removeEdges(removed)
    }
}

extension KeyedGraph where VertexValue == NoValue {
    /// Removes every vertex that matches a condition, together with the edges that touch it.
    ///
    /// ```swift
    /// roads.removeVertices { $0.hasPrefix("Old") }
    /// ```
    ///
    /// The remaining vertices and edges keep their order. If the condition throws, the graph does not change.
    ///
    /// - Parameter shouldRemove: Receives each key and returns whether to remove the vertex.
    /// - Complexity: O(V + E).
    @inlinable
    public mutating func removeVertices(where shouldRemove: (Key) throws -> Bool) rethrows {
        removeVertices(Set(try storage.keys.filter(shouldRemove)))
    }
}

extension InlineGraph {
    /// Removes every edge that matches a condition.
    ///
    /// ```swift
    /// trains.removeEdges { $0.destination == "Rome" }
    /// ```
    ///
    /// The vertices stay, and the remaining edges keep their order. If the condition throws, the graph does not change.
    ///
    /// - Parameter shouldRemove: Receives each edge and returns whether to remove it.
    /// - Complexity: O(V + E).
    @inlinable
    public mutating func removeEdges(where shouldRemove: (Edge) throws -> Bool) rethrows {
        adjacency = try adjacency.mapValues { row in try row.filter { try !shouldRemove($0) } }
    }

    /// Removes every vertex that matches a condition, together with the edges that touch it.
    ///
    /// ```swift
    /// trains.removeVertices { closed.contains($0) }
    /// ```
    ///
    /// The remaining vertices and edges keep their order. If the condition throws, the graph does not change.
    ///
    /// - Parameter shouldRemove: Receives each vertex and returns whether to remove it.
    /// - Complexity: O(V + E).
    @inlinable
    public mutating func removeVertices(where shouldRemove: (Vertex) throws -> Bool) rethrows {
        let removed = Set(try adjacency.keys.filter(shouldRemove))
        guard !removed.isEmpty else { return }
        adjacency.removeAll { removed.contains($0.key) }
        removeEdges { removed.contains($0.destination) }
    }
}

extension StorageBackedAdjacencyList {
    /// Removes every edge that matches a condition, together with its properties.
    ///
    /// ```swift
    /// roads.removeEdges { _, road in road.distance > 450 }
    /// ```
    ///
    /// The vertices stay, and the remaining edges keep their descriptors and order.
    /// If the condition throws, the graph does not change.
    ///
    /// - Parameter shouldRemove: Receives each edge and its properties, and returns whether to remove the edge.
    /// - Complexity: O(V + E) with ordered storage. Other stores remove one edge at a time.
    @inlinable
    public mutating func removeEdges(where shouldRemove: (EdgeDescriptor, EdgeProperties) throws -> Bool) rethrows {
        remove(edges: try edges().filter { try shouldRemove($0, self[$0]) })
    }

    /// Removes every vertex that matches a condition, together with its properties and the edges that touch it.
    ///
    /// ```swift
    /// roads.removeVertices { stop, _ in closed.contains(stop) }
    /// ```
    ///
    /// The remaining vertices and edges keep their descriptors and order. If the condition throws, the graph does not change.
    ///
    /// - Parameter shouldRemove: Receives each vertex and its properties, and returns whether to remove the vertex.
    /// - Complexity: O(V + E) with ordered storage. Other stores remove one edge at a time.
    @inlinable
    public mutating func removeVertices(where shouldRemove: (VertexDescriptor, VertexProperties) throws -> Bool) rethrows {
        let vertices = try vertices().filter { try shouldRemove($0, self[$0]) }
        guard !vertices.isEmpty else { return }
        let removed = Set(vertices)
        let incident = edges().filter { edge in
            guard let (source, destination) = edgeStorage.endpoints(of: edge) else { return false }
            return removed.contains(source) || removed.contains(destination)
        }
        remove(edges: incident)
        vertexStorage.remove(vertices: vertices)
        for vertex in vertices {
            edgeStorage.removeIsolatedVertex(vertex)
            vertexPropertyStorage.removeValue(forKey: vertex, defaultValue: .init())
        }
    }

    @inlinable
    mutating func remove(edges: [EdgeDescriptor]) {
        edgeStorage.remove(edges: edges)
        for edge in edges { edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init()) }
    }
}
