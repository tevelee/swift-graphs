extension VertexPropertyGraph {
    /// Reads one vertex property by key path, for example `graph.vertexMap(of: \.name)`.
    /// The map captures this graph value. Recreate it to read later changes to a value-type graph.
    public func vertexMap<Value>(of field: KeyPath<VertexProperties, Value>) -> some PropertyMap<VertexDescriptor, Value> {
        vertexMap { self[$0][keyPath: field] }
    }
}
extension EdgePropertyGraph {
    /// Reads one edge property by key path, for example `graph.edgeMap(of: \.minutes)`.
    /// The map captures this graph value. Recreate it to read later changes to a value-type graph.
    public func edgeMap<Value>(of field: KeyPath<EdgeProperties, Value>) -> some PropertyMap<EdgeDescriptor, Value> {
        edgeMap { self[$0][keyPath: field] }
    }
}
