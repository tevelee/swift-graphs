/// A protocol for graphs that support mutable vertex properties.
///
/// Vertex mutable property graphs allow both reading and writing vertex properties,
/// enabling dynamic modification of vertex data during graph operations.
public protocol MutableVertexPropertyGraph: VertexPropertyGraph, VertexMutableGraph {
    subscript(vertex: VertexDescriptor) -> VertexProperties { get set }
}

extension MutableVertexPropertyGraph {
    @discardableResult
    @inlinable
    public mutating func addVertex(configure: (inout VertexProperties) -> Void) -> VertexDescriptor {
        let vertex = addVertex()
        var properties = self[vertex]
        configure(&properties)
        self[vertex] = properties
        return vertex
    }
}

/// A protocol for graphs that support mutable edge properties.
///
/// Edge mutable property graphs allow both reading and writing edge properties,
/// enabling dynamic modification of edge data during graph operations.
public protocol MutableEdgePropertyGraph: EdgePropertyGraph, EdgeMutableGraph {
    subscript(edge: EdgeDescriptor) -> EdgeProperties { get set }
}

extension MutableEdgePropertyGraph {
    @discardableResult
    @inlinable
    public mutating func addEdge(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        configure: (inout EdgeProperties) -> Void
    ) -> EdgeDescriptor? {
        guard let edge = addEdge(from: source, to: destination) else { return nil }
        var properties = self[edge]
        configure(&properties)
        self[edge] = properties
        return edge
    }
}

/// A protocol for graphs that support mutable properties for both vertices and edges.
///
/// Mutable property graphs combine vertex and edge mutable property capabilities,
/// providing complete flexibility for modifying graph data during operations.
public protocol MutablePropertyGraph: MutableGraph, PropertyGraph, MutableVertexPropertyGraph, MutableEdgePropertyGraph {}

extension MutablePropertyGraph {
    // Register each label once, before inserting any edges. A batch needs
    // storage proportional to its distinct labels, even for many parallel edges.
    @inlinable
    mutating func addLabeledVertices<Label: Hashable, Input>(
        providing property: WritableKeyPath<VertexProperties, Label>,
        edges: [Input],
        endpoints: (Input) -> (Label, Label)
    ) -> [Label: VertexDescriptor] {
        var vertices: [Label: VertexDescriptor] = [:]
        func register(_ label: Label) {
            guard vertices[label] == nil else { return }
            vertices[label] = addVertex { $0[keyPath: property] = label }
        }
        for edge in edges {
            let (source, destination) = endpoints(edge)
            register(source)
            register(destination)
        }
        return vertices
    }

    /// Adds multiple edges to the graph by creating vertices from labels.
    ///
    /// Each call creates one vertex per distinct label in the batch, in order of
    /// first appearance (source before destination). Edges are added in input order.
    ///
    /// - Parameters:
    ///   - property: A key path to the vertex property used for labeling
    ///   - edges: An array of tuples specifying source and destination labels for each edge
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        edges: [(source: V, destination: V)]
    ) {
        let labelToVertex = addLabeledVertices(providing: property, edges: edges) { $0 }
        for (sourceLabel, destinationLabel) in edges {
            let source = labelToVertex[sourceLabel]!
            let destination = labelToVertex[destinationLabel]!
            addEdge(from: source, to: destination)
        }
    }

    /// Adds multiple edges to the graph by creating vertices from labels using a result builder.
    ///
    /// Each call creates one vertex per distinct label in the batch, in order of
    /// first appearance (source before destination). Edges are added in input order.
    ///
    /// - Parameters:
    ///   - property: A key path to the vertex property used for labeling
    ///   - edges: A closure building edges using the `-->` operator
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        @ArrayBuilder<(source: V, destination: V)> edges: () -> [(source: V, destination: V)]
    ) {
        addEdges(providing: property, edges: edges())
    }
}

extension MutablePropertyGraph {
    /// Adds multiple edges to the graph by creating vertices from labels, with edge property configuration.
    ///
    /// Each call creates one vertex per distinct label in the batch, in order of
    /// first appearance (source before destination). Edges are added in input order.
    ///
    /// - Parameters:
    ///   - property: A key path to the vertex property used for labeling
    ///   - edges: An array of tuples specifying source label, destination label, and a configuration closure for each edge
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        edges: [(source: V, destination: V, configure: (inout EdgeProperties) -> Void)]
    ) {
        let labelToVertex = addLabeledVertices(providing: property, edges: edges) { ($0.source, $0.destination) }
        for (sourceLabel, destinationLabel, configure) in edges {
            let source = labelToVertex[sourceLabel]!
            let destination = labelToVertex[destinationLabel]!
            addEdge(from: source, to: destination, configure: configure)
        }
    }

    /// Adds multiple edges to the graph by creating vertices from labels, with edge property configuration using a result builder.
    ///
    /// Each call creates one vertex per distinct label in the batch, in order of
    /// first appearance (source before destination). Edges are added in input order.
    ///
    /// - Parameters:
    ///   - property: A key path to the vertex property used for labeling
    ///   - edges: A closure building edges using the `-->` and `|` operators
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        @ArrayBuilder<(source: V, destination: V, configure: (inout EdgeProperties) -> Void)> edges: () -> [(
            source: V, destination: V, configure: (inout EdgeProperties) -> Void
        )]
    ) {
        addEdges(providing: property, edges: edges())
    }
}
