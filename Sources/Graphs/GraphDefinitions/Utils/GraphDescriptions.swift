// Printing a stored graph or a path shows its vertices and edges. The synthesized text would list every storage field.

extension IncidenceGraph where Self: VertexListGraph {
    /// One line per vertex, with an arrow to the destination of each outgoing edge.
    func adjacencyText(value: (EdgeDescriptor) -> String? = { _ in nil }) -> String {
        adjacencyText(for: vertices()) { vertex in
            outgoingEdges(of: vertex).compactMap { edge -> String? in
                guard let destination = destination(of: edge) else { return nil }
                return value(edge).map { "\(destination) (\($0))" } ?? "\(destination)"
            }
        }
    }

    func adjacencyText(for vertices: some Sequence<VertexDescriptor>, destinations: (VertexDescriptor) -> [String]) -> String {
        let rows = vertices.map { vertex -> String in
            let destinations = destinations(vertex)
            return destinations.isEmpty ? "\(vertex)" : "\(vertex) → \(destinations.joined(separator: ", "))"
        }
        return rows.isEmpty ? "(empty)" : rows.joined(separator: "\n")
    }
}

extension GraphPath: CustomStringConvertible {
    /// The vertices in order, such as `A → B → C`.
    public var description: String {
        vertices.map { "\($0)" }.joined(separator: " → ")
    }
}

extension SimpleEdge: CustomStringConvertible {
    /// The endpoints, such as `A → B`.
    public var description: String { "\(source) → \(destination)" }
}

extension KeyedEdge: CustomStringConvertible {
    /// The endpoints, such as `A → B`. Parallel edges have the same text and remain distinct.
    public var description: String { "\(source) → \(destination)" }
}

extension KeyedGraph: CustomStringConvertible {
    /// One line per vertex, such as `A → B (4), C (9)`. Edge values are in parentheses unless they are `Void`.
    /// Read a vertex value with ``subscript(_:)-(Key)``.
    public var description: String {
        adjacencyText { EdgeValue.self == Void.self || EdgeValue.self == NoValue.self ? nil : "\(self[$0])" }
    }
}

extension InlineGraph: CustomStringConvertible {
    /// One line per vertex, such as `A → B, C`.
    public var description: String { adjacencyText() }
}

extension StorageBackedAdjacencyList: CustomStringConvertible {
    /// One line per vertex, such as `v0 → v1, v2`.
    public var description: String { adjacencyText() }
}

extension AdjacencyMatrix: CustomStringConvertible {
    /// One line per vertex, such as `v0 → v1, v2`.
    public var description: String { adjacencyText() }
}

// Descriptors count up from zero in the order they were added.

extension OrderedVertexStorage.Vertex: CustomStringConvertible {
    public var description: String { "v\(id)" }
}

extension AdjacencyMatrix.Vertex: CustomStringConvertible {
    public var description: String { "v\(id)" }
}

extension AdjacencyMatrix.Edge: CustomStringConvertible {
    public var description: String { "e\(id)" }
}

extension OrderedEdgeStorage.Edge: CustomStringConvertible {
    public var description: String { "e\(id)" }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    extension CSREdgeStorage.Edge: CustomStringConvertible {
        public var description: String { "e\(id)" }
    }

    extension COOEdgeStorage.Edge: CustomStringConvertible {
        public var description: String { "e\(id)" }
    }

    extension BinaryEdgeStore.Edge: CustomStringConvertible {
        public var description: String { "e\(id)" }
    }
#endif
