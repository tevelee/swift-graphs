extension Tree where Self: BidirectionalGraph, VertexDescriptor: Equatable {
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

extension Tree where Self: TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Computes a value along the unique path from the root to each vertex.
    ///
    /// The root receives the initial value. Each child receives the result of
    /// extending its parent's value across the connecting edge, exactly once.
    ///
    /// ```swift
    /// let totals = tree.pathValues(initial: 0) { cost, edge in cost + tree[edge] }
    /// ```
    ///
    /// - Complexity: O(V) expected time and space for constant-time extensions
    ///   and linear iteration over the tree.
    public func pathValues<Value>(
        initial: Value,
        extending extend: (Value, EdgeDescriptor) throws -> Value
    ) rethrows -> [VertexDescriptor: Value] {
        var values = [root: initial]
        let complete = try topologicalPass(
            in: &values,
            label: { map, vertex in map[vertex] },
            send: { map, parent, edge, child in
                map.updateValue(try extend(parent, edge), forKey: child)
                return true
            }
        )
        return complete ? values : [:]
    }
}
