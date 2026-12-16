extension RootedTree where Self: BidirectionalGraph, VertexDescriptor: Equatable {
    /// Returns the unique path from this tree's root to the destination.
    ///
    /// The path to the root contains just the root. A missing parent before
    /// reaching the root gives nil, including for vertices outside a rooted subtree.
    /// - Complexity: O(d + 1) time and space for depth d with constant-time parent lookups.
    public func path(to destination: VertexDescriptor) -> Path<VertexDescriptor, EdgeDescriptor>? {
        let cancellation = GraphCancellation(Self.self)
        return Path(
            rootedAt: root,
            to: destination,
            in: self,
            following: {
                cancellation.hasRunOut ? nil : parentEdge(of: $0)
            }
        )
    }
}

extension RootedForest where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Computes a value along the unique path from each component root to its descendants.
    ///
    /// Each root receives the initial value. Each child receives the result of
    /// extending its parent's value across the connecting edge, exactly once.
    ///
    /// ```swift
    /// let totals = tree.pathValues(initial: 0) { cost, edge in cost + tree[edge] }
    /// ```
    ///
    /// - Complexity: O(V) expected time and space for constant-time extensions
    ///   and linear iteration over the forest.
    public func pathValues<Value>(
        initial: Value,
        extending extend: (Value, EdgeDescriptor) throws -> Value
    ) rethrows -> [VertexDescriptor: Value] {
        var values: [VertexDescriptor: Value] = [:]
        let complete = try topologicalPass(
            in: &values,
            label: { map, vertex -> Value? in
                // Only roots have no earlier parent to supply their value.
                if let value = map[vertex] { return value }
                map.updateValue(initial, forKey: vertex)
                return initial
            },
            send: { map, parent, edge, child in
                map.updateValue(try extend(parent, edge), forKey: child)
                return true
            }
        )
        return complete ? values : [:]
    }
}
