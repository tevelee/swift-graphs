/// A protocol for graphs that support mutable vertex properties.
///
/// Vertex mutable property graphs allow both reading and writing vertex properties,
/// enabling dynamic modification of vertex data during graph operations.
public protocol MutableVertexPropertyGraph<VertexDescriptor, EdgeDescriptor>: VertexPropertyGraph, VertexMutableGraph {
    subscript(vertex: VertexDescriptor) -> VertexProperties { get set }
}

extension MutableVertexPropertyGraph {
    /// Adds a vertex and sets its properties.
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

extension MutableBipartiteGraph where Self: MutableVertexPropertyGraph {
    /// Adds a vertex to the chosen partition and configures its initial properties once.
    @discardableResult
    @inlinable
    public mutating func addVertex(
        to partition: BipartitePartition,
        configure: (inout VertexProperties) -> Void
    ) -> VertexDescriptor {
        let vertex = addVertex(to: partition)
        configure(&self[vertex])
        return vertex
    }
}

/// A protocol for graphs that support mutable edge properties.
///
/// Edge mutable property graphs allow both reading and writing edge properties,
/// enabling dynamic modification of edge data during graph operations.
public protocol MutableEdgePropertyGraph<VertexDescriptor, EdgeDescriptor>: EdgePropertyGraph, EdgeMutableGraph {
    subscript(edge: EdgeDescriptor) -> EdgeProperties { get set }
}

extension MutableEdgePropertyGraph {
    /// Adds an edge and sets its properties. Returns `nil` if the graph rejects the edge.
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
public protocol MutablePropertyGraph<VertexDescriptor, EdgeDescriptor>: MutableGraph, PropertyGraph, MutableVertexPropertyGraph, MutableEdgePropertyGraph {}

extension MutableVertexPropertyGraph where Self: EdgeMutableGraph {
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
    /// - Returns: The vertex created for each distinct label. Use it to connect later edges to the same vertices.
    @discardableResult
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        edges: [(source: V, destination: V)]
    ) -> [V: VertexDescriptor] {
        let labelToVertex = addLabeledVertices(providing: property, edges: edges) { $0 }
        for (sourceLabel, destinationLabel) in edges {
            let source = labelToVertex[sourceLabel]!
            let destination = labelToVertex[destinationLabel]!
            addEdge(from: source, to: destination)
        }
        return labelToVertex
    }

    /// Adds multiple edges to the graph by creating vertices from labels using a result builder.
    ///
    /// Each call creates one vertex per distinct label in the batch, in order of
    /// first appearance (source before destination). Edges are added in input order.
    ///
    /// - Parameters:
    ///   - property: A key path to the vertex property used for labeling
    ///   - edges: A closure that lists the source and destination labels of each edge
    /// - Returns: The vertex created for each distinct label. Use it to connect later edges to the same vertices.
    @discardableResult
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        @ArrayBuilder<(source: V, destination: V)> edges: () -> [(source: V, destination: V)]
    ) -> [V: VertexDescriptor] {
        addEdges(providing: property, edges: edges())
    }
}

extension MutableVertexPropertyGraph where Self: MutableEdgePropertyGraph {
    /// Adds multiple edges to the graph by creating vertices from labels, with edge property configuration.
    ///
    /// Each call creates one vertex per distinct label in the batch, in order of
    /// first appearance (source before destination). Edges are added in input order.
    ///
    /// - Parameters:
    ///   - property: A key path to the vertex property used for labeling
    ///   - edges: An array of tuples specifying source label, destination label, and a configuration closure for each edge
    /// - Returns: The vertex created for each distinct label. Use it to connect later edges to the same vertices.
    @discardableResult
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        edges: [(source: V, destination: V, configure: (inout EdgeProperties) -> Void)]
    ) -> [V: VertexDescriptor] {
        let labelToVertex = addLabeledVertices(providing: property, edges: edges) { ($0.source, $0.destination) }
        for (sourceLabel, destinationLabel, configure) in edges {
            let source = labelToVertex[sourceLabel]!
            let destination = labelToVertex[destinationLabel]!
            addEdge(from: source, to: destination, configure: configure)
        }
        return labelToVertex
    }

    /// Adds multiple edges to the graph by creating vertices from labels, with edge property configuration using a result builder.
    ///
    /// Each call creates one vertex per distinct label in the batch, in order of
    /// first appearance (source before destination). Edges are added in input order.
    ///
    /// - Parameters:
    ///   - property: A key path to the vertex property used for labeling
    ///   - edges: A closure that lists the source label, destination label and configuration closure of each edge
    /// - Returns: The vertex created for each distinct label. Use it to connect later edges to the same vertices.
    @discardableResult
    @inlinable
    public mutating func addEdges<V: Hashable>(
        providing property: WritableKeyPath<VertexProperties, V>,
        @ArrayBuilder<(source: V, destination: V, configure: (inout EdgeProperties) -> Void)> edges: () -> [(
            source: V, destination: V, configure: (inout EdgeProperties) -> Void
        )]
    ) -> [V: VertexDescriptor] {
        addEdges(providing: property, edges: edges())
    }
}
