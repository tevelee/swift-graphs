extension InlineGraph where Edge == SimpleEdge<Vertex> {
    /// Copies the vertices and edges of another graph, such as a filtered view, into a graph you can edit.
    ///
    /// ```swift
    /// var open = InlineGraph(trains.filterVertices { $0 != "Paris" })
    /// open.addEdge(from: "London", to: "Brussels")
    /// ```
    ///
    /// The copy reads the vertex listing once and visits each distinct vertex in first encounter order.
    /// It preserves outgoing edge order and parallel edges. An undirected edge becomes two directed ones.
    /// Edges without a destination are skipped.
    /// - Complexity: Expected O(V + E).
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph>(_ graph: Original) where Original.VertexDescriptor == Vertex {
        self.init()
        let cancellation = GraphCancellation(Original.self)
        let vertices = graph.vertexIndex().descriptors.elements
        cancellation.forEach(vertices) { addVertex($0) }
        cancellation.forEach(vertices) { source in
            graph.forEachDestination(from: source, cancellation: cancellation) { _, destination in
                addEdge(from: source, to: destination)
            }
        }
    }
}

extension KeyedGraph where VertexValue == NoValue {
    /// Copies the vertices, edges and edge values of another graph, such as a filtered view, into a graph you can edit.
    ///
    /// ```swift
    /// var open = WeightedGraph(roads.filterVertices { $0 != "LA" })
    /// open.addEdge(from: "SF", to: "Vegas", value: 570)
    /// ```
    ///
    /// The copy reads the vertex listing once and visits each distinct vertex in first encounter order.
    /// It preserves outgoing edge order and parallel edges. An undirected edge becomes two directed ones.
    /// Edges without a destination are skipped. The copied edges have new descriptors.
    ///
    /// On a cancellation-aware view, if reading an edge value cancels the task,
    /// the copy stops before inserting that edge.
    /// - Complexity: Expected O(V + E).
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: Original)
    where Original.VertexDescriptor == Key, Original.Payload == EdgeValue {
        self.init(graph, weight: .value)
    }

    /// Copies the vertices and edges of another graph and computes the value of each edge.
    ///
    /// ```swift
    /// let hops = WeightedGraph(trains, weight: .unit)
    /// let hours = WeightedGraph(roads, weight: .value { Double($0) / 100 })
    /// ```
    ///
    /// The copy reads the vertex listing once and visits each distinct vertex in first encounter order.
    /// It preserves outgoing edge order and parallel edges. An undirected edge becomes two directed ones.
    /// Edges without a destination are skipped. The copied edges have new descriptors.
    ///
    /// On a cancellation-aware view, if computing a weight cancels the task,
    /// the copy stops before inserting that edge.
    /// - Complexity: Expected O(V + E).
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph>(_ graph: Original, weight: CostDefinition<Original, EdgeValue>)
    where Original.VertexDescriptor == Key {
        self.init(graph, vertexValue: { _ in NoValue() }, weight: weight)
    }
}

extension KeyedGraph {
    /// Copies the structure and stored vertex and edge values into an editable graph.
    ///
    /// Use `KeyedGraph(copying: view)` to keep both values or `WeightedGraph(view)`
    /// to keep only edge values. Named properties are separate and are not copied.
    ///
    /// The copy visits each distinct vertex in first encounter order, including
    /// isolates. It preserves outgoing edge order and parallel edges. Each incidence
    /// of an undirected edge becomes a directed edge. Edges without a destination
    /// are skipped. Look up edge descriptors again in the copy.
    ///
    /// On a cancellation-aware view, if reading a value cancels the task,
    /// the copy stops before inserting that vertex or edge.
    /// - Complexity: Expected O(V + E) with constant-time value reads.
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph & VertexValuedGraph & EdgeValuedGraph>(copying graph: Original)
    where Original.VertexDescriptor == Key, Original.VertexPayload == VertexValue, Original.Payload == EdgeValue {
        self.init(graph, vertexValue: graph.storedValue(of:), weight: .value)
    }

    /// Copies the graph, computing one stored value per vertex and one per directed edge.
    ///
    /// ```swift
    /// let roads = KeyedGraph(
    ///     streets,
    ///     vertexValue: { streets[$0][Name.self] },
    ///     weight: .property(Minutes.self)
    /// )
    /// ```
    ///
    /// The copy keeps the original vertex descriptors as keys. It reads each distinct
    /// vertex once in first encounter order, including isolates. It preserves outgoing
    /// edge order and parallel edges. Each undirected incidence becomes a directed
    /// edge with its own weight. Edges without a destination are skipped. Look up
    /// edge descriptors again in the copy.
    ///
    /// Both computations run synchronously. The result stores their values, so
    /// selecting a reference keeps the same object. You can share the result across
    /// tasks when the keys and both value types are `Sendable`.
    ///
    /// On a cancellation-aware view, if computing a value cancels the task,
    /// the copy stops before inserting that vertex or edge.
    /// - Complexity: Expected O(V + E) with constant-time value computations.
    @inlinable
    public init<Original: IncidenceGraph & VertexListGraph>(
        _ graph: Original,
        vertexValue: (Key) -> VertexValue,
        weight: CostDefinition<Original, EdgeValue>
    ) where Original.VertexDescriptor == Key {
        let cancellation = GraphCancellation(Original.self)
        let vertices = graph.vertexIndex().descriptors.elements
        self.init(minimumVertexCapacity: vertices.count)
        cancellation.forEach(vertices) { key in
            guard let value = cancellation.checkedRead(vertexValue(key)) else { return }
            _ = index(of: key, addingWith: value)
        }
        cancellation.forEach(vertices) { source in
            graph.forEachDestination(from: source, cancellation: cancellation) { edge, destination in
                guard let value = cancellation.checkedRead(weight.costToExplore(edge, graph)) else { return }
                addEdge(from: source, to: destination, value: value)
            }
        }
    }
}
