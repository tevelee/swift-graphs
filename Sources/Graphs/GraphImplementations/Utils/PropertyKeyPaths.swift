private struct KeyPathMap<Key, Properties, Value>: PropertyMap {
    let properties: (Key) -> Properties
    let field: KeyPath<Properties, Value>
    subscript(key: Key) -> Value { properties(key)[keyPath: field] }
}

extension VertexPropertyGraph {
    /// Reads one vertex property by key path, for example `graph.vertexMap(of: \.name)`.
    /// The map captures this graph value. Recreate it to read later changes to a value-type graph.
    public func vertexMap<Value>(of field: KeyPath<VertexProperties, Value>) -> some PropertyMap<VertexDescriptor, Value> {
        KeyPathMap<VertexDescriptor, VertexProperties, Value>(properties: { self[$0] }, field: field)
    }
}
extension EdgePropertyGraph {
    /// Reads one edge property by key path, for example `graph.edgeMap(of: \.minutes)`.
    /// The map captures this graph value. Recreate it to read later changes to a value-type graph.
    public func edgeMap<Value>(of field: KeyPath<EdgeProperties, Value>) -> some PropertyMap<EdgeDescriptor, Value> {
        KeyPathMap<EdgeDescriptor, EdgeProperties, Value>(properties: { self[$0] }, field: field)
    }
}
