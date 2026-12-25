extension VertexPropertyGraph {
    /// Reads a vertex property by its key, including the key's default for unset values.
    /// The map captures the graph value at creation.
    @inlinable
    public func vertexMap<P: VertexProperty>(of property: P.Type) -> some PropertyMap<VertexDescriptor, P.Value> {
        vertexMap { self[$0][property] }
    }

    /// Reads one vertex property by key path, for example `graph.vertexMap(of: \.name)`.
    /// The map captures this graph value. Recreate it to read later changes to a value-type graph.
    @inlinable
    public func vertexMap<Value>(of field: KeyPath<VertexProperties, Value>) -> some PropertyMap<VertexDescriptor, Value> {
        vertexMap { self[$0][keyPath: field] }
    }
}
extension EdgePropertyGraph {
    /// Reads an edge property by its key, including the key's default for unset values.
    /// The map captures the graph value at creation.
    @inlinable
    public func edgeMap<P: EdgeProperty>(of property: P.Type) -> some PropertyMap<EdgeDescriptor, P.Value> {
        edgeMap { self[$0][property] }
    }

    /// Reads one edge property by key path, for example `graph.edgeMap(of: \.minutes)`.
    /// The map captures this graph value. Recreate it to read later changes to a value-type graph.
    @inlinable
    public func edgeMap<Value>(of field: KeyPath<EdgeProperties, Value>) -> some PropertyMap<EdgeDescriptor, Value> {
        edgeMap { self[$0][keyPath: field] }
    }
}
