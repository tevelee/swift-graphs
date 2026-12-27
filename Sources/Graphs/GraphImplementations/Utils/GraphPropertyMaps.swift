/// A read-only property map that evaluates its function on every access.
public struct ComputedPropertyMap<Key, Value>: PropertyMap {
    @usableFromInline let read: (Key) -> Value
    @usableFromInline let canMemoize: (() -> Bool)?

    @inlinable
    init(canMemoize: (() -> Bool)?, read: @escaping (Key) -> Value) {
        self.read = read
        self.canMemoize = canMemoize
    }

    /// Stores the reader without evaluating it.
    @inlinable
    public init(_ read: @escaping (Key) -> Value) { self.init(canMemoize: nil, read: read) }

    /// Computes the value for this key.
    @inlinable
    public subscript(key: Key) -> Value { read(key) }
}

extension ComputedPropertyMap: ConditionalMemoization {}

extension Graph {
    /// Infers vertex keys for a computed map. For example, bind an existing single-source query
    /// with `graph.vertexMap { graph.unweightedDistances(from: $0) }`.
    @inlinable
    public func vertexMap<Value>(_ read: @escaping (VertexDescriptor) -> Value) -> ComputedPropertyMap<VertexDescriptor, Value> {
        .init(read)
    }

    /// Infers edge keys for a computed map.
    @inlinable
    public func edgeMap<Value>(_ read: @escaping (EdgeDescriptor) -> Value) -> ComputedPropertyMap<EdgeDescriptor, Value> {
        .init(read)
    }

    /// Binds an edge cost definition to this graph. Use descriptors from this graph only.
    @inlinable
    public func costs<Value>(_ cost: CostDefinition<Self, Value>) -> ComputedPropertyMap<EdgeDescriptor, Value> {
        .init(canMemoize: cost.canMemoize) { [read = cost.costToExplore] in read($0, self) }
    }
}
