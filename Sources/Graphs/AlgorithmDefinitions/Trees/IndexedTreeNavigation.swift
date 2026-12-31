extension IndexedRootedTree {
    /// Returns the saved parent, or nil at the root or outside this tree.
    /// - Complexity: Expected O(1) time and space.
    @inlinable
    public func parent(of vertex: VertexDescriptor) -> VertexDescriptor? {
        guard let i = preorderIndex(of: vertex), i != bounds.lowerBound else { return nil }
        return storage.order[storage.nodes[i].parent]
    }

    /// Visits the parent and each successive ancestor through this tree's root.
    /// - Complexity: One expected O(1) lookup on first use, then O(1) time per ancestor and O(1) additional space.
    @inlinable
    public func ancestors(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        let cancellation = GraphCancellation(Self.self)
        return sequence(state: Int?.none) { position in
            guard !cancellation.hasRunOut, let i = position ?? preorderIndex(of: vertex), i != bounds.lowerBound else { return nil }
            let parent = storage.nodes[i].parent
            position = parent
            return storage.order[parent]
        }
    }

    /// Visits the immediate children in outgoing edge order, skipping their descendants.
    /// - Complexity: One expected O(1) lookup, then O(1) time per child and O(1) additional space.
    @inlinable
    public func children(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        let cancellation = GraphCancellation(Self.self)
        let descendants = subtree(rootedAt: vertex)?.bounds.dropFirst() ?? 0 ..< 0
        return sequence(state: descendants) { remaining in
            guard !cancellation.hasRunOut, let child = remaining.first else { return nil }
            // The first position after this child's subtree is its next sibling, if any.
            remaining = storage.nodes[child].end ..< remaining.upperBound
            return storage.order[child]
        }
    }
}

extension ForestIndex where Component == IndexedRootedTree<Base> {
    /// Returns the saved parent, or nil at a root or outside this forest.
    /// - Complexity: Expected O(1) time and space.
    @inlinable
    public func parent(of vertex: VertexDescriptor) -> VertexDescriptor? {
        tree(containing: vertex)?.parent(of: vertex)
    }

    /// Visits ancestors from the parent through this component's root.
    /// - Complexity: Expected O(1) setup, O(1) time per ancestor and O(1) additional space.
    @inlinable
    public func ancestors(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        CollectionOfOne(vertex).lazy.compactMap { tree(containing: $0) }.flatMap { $0.ancestors(of: vertex) }
    }

    /// Visits immediate children in the component's outgoing edge order.
    /// - Complexity: Expected O(1) setup, O(1) time per child and O(1) additional space.
    @inlinable
    public func children(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        CollectionOfOne(vertex).lazy.compactMap { tree(containing: $0) }.flatMap { $0.children(of: vertex) }
    }
}
