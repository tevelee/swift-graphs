import OrderedCollections

/// Assigns a dense position to each distinct descriptor, in first encounter order.
///
/// Build with `vertexIndex()` or `edgeIndex()`. Keep the index for a fixed set of
/// descriptors and reuse its positions across any number of property maps.
public struct DescriptorIndex<Descriptor: Hashable>: PropertyMap {
    /// The inverse mapping. Read `descriptors[position]` to recover a descriptor.
    public let descriptors: OrderedSet<Descriptor>

    @inlinable
    init(descriptors: some Sequence<Descriptor>) {
        self.descriptors = .init(descriptors)
    }

    /// The zero-based position of a descriptor, or nil if it was absent. Expected O(1).
    @inlinable
    public subscript(descriptor: Descriptor) -> Int? { descriptors.firstIndex(of: descriptor) }

    /// Creates independent array-backed storage with one slot per distinct descriptor.
    /// - Precondition: Access the resulting map only with descriptors in this index.
    /// - Complexity: O(n) time and space for n distinct descriptors.
    @inlinable
    public func map<Value>(repeating value: Value) -> IndexedPropertyMap<Descriptor, Value> {
        IndexedPropertyMap(count: descriptors.count, repeating: value) { descriptor in
            guard let position = self[descriptor] else { preconditionFailure("Descriptor outside the index") }
            return position
        }
    }
}

extension DescriptorIndex: Sendable where Descriptor: Sendable {}

extension VertexListGraph where VertexDescriptor: Hashable {
    /// Indexes all vertices in listing order, including isolates. Expected O(V) time and space.
    @inlinable
    public func vertexIndex() -> DescriptorIndex<VertexDescriptor> {
        DescriptorIndex(descriptors: OrderedSet(vertices()))
    }
}

extension EdgeListGraph where EdgeDescriptor: Hashable {
    /// Indexes distinct descriptors in edge list order. Expected O(E) time and space.
    ///
    /// Equal descriptors share a slot. An undirected edge list can omit the reverse
    /// orientation. Only descriptors returned by `edges()` are included.
    @inlinable
    public func edgeIndex() -> DescriptorIndex<EdgeDescriptor> {
        DescriptorIndex(descriptors: OrderedSet(edges()))
    }
}
