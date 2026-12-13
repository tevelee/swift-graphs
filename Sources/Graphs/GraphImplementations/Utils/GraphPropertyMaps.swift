/// A read-only property map that evaluates its function on every access.
public struct ComputedPropertyMap<Key, Value>: PropertyMap {
    private let read: (Key) -> Value

    /// Stores the reader without evaluating it.
    public init(_ read: @escaping (Key) -> Value) { self.read = read }

    /// Computes the value for this key.
    public subscript(key: Key) -> Value { read(key) }
}

extension Graph {
    /// Infers vertex keys for a computed map. For example, bind an existing single-source query
    /// with `graph.vertexMap { graph.unweightedDistances(from: $0) }`.
    public func vertexMap<Value>(_ read: @escaping (VertexDescriptor) -> Value) -> ComputedPropertyMap<VertexDescriptor, Value> {
        .init(read)
    }

    /// Infers edge keys for a computed map.
    public func edgeMap<Value>(_ read: @escaping (EdgeDescriptor) -> Value) -> ComputedPropertyMap<EdgeDescriptor, Value> {
        .init(read)
    }

    /// Binds an edge cost definition to this graph. Use descriptors from this graph only.
    public func costs<Value>(_ cost: CostDefinition<Self, Value>) -> ComputedPropertyMap<EdgeDescriptor, Value> {
        edgeMap { cost.costToExplore($0, self) }
    }
}
