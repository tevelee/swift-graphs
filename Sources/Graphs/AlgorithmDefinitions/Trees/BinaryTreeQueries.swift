extension RootedTree where Self: BinaryIncidenceGraph {
    /// Visits the left subtree, the vertex and the right subtree, lazily.
    ///
    /// Each iterator uses O(height) space and reads each pair of positions
    /// once. An infinite left descent has no first vertex. Index through a
    /// finite depth before traversing such a tree.
    @inlinable
    public func inorder() -> some Sequence<VertexDescriptor> {
        typealias Frame = (vertex: VertexDescriptor, right: EdgeDescriptor?)
        let stack: [Frame] = []
        return sequence(state: (next: Optional(root), stack: stack)) { state -> VertexDescriptor? in
            while let vertex = state.next {
                guard !hasRunOut else { return nil }
                let pair = binaryEdges(of: vertex)
                state.stack.append((vertex, pair.right))
                state.next = binaryNeighbor(along: pair.left)
            }
            guard !hasRunOut, let frame = state.stack.popLast() else { return nil }
            state.next = binaryNeighbor(along: frame.right)
            return hasRunOut ? nil : frame.vertex
        }
    }
}

extension BinaryIncidenceGraph where EdgeDescriptor: Equatable {
    /// Returns the position occupied by this edge, or nil if neither position
    /// contains it. Compares descriptors to distinguish parallel edges.
    @inlinable
    public func position(of edge: EdgeDescriptor) -> BinaryChildPosition? {
        guard !hasRunOut, let parent = source(of: edge), !hasRunOut else { return nil }
        let pair = binaryEdges(of: parent)
        guard !hasRunOut else { return nil }
        if pair.left == edge { return hasRunOut ? nil : .left }
        guard !hasRunOut, pair.right == edge, !hasRunOut else { return nil }
        return .right
    }
}

extension RootedTree where Self: BinaryIncidenceGraph {
    /// Follows positions from the root, returning nil at the first vacant position.
    /// An empty sequence selects the root. Uses O(1) additional space.
    @inlinable
    public func descendant(at positions: some Sequence<BinaryChildPosition>) -> VertexDescriptor? {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return nil }
        var vertex = root
        for position in cancellation.elements(positions) {
            let child = position == .left ? leftNeighbor(of: vertex) : rightNeighbor(of: vertex)
            guard let child else { return nil }
            vertex = child
        }
        return cancellation.hasRunOut ? nil : vertex
    }
}

extension RootedTree where Self: BinaryIncidenceGraph & BidirectionalGraph, VertexDescriptor: Equatable, EdgeDescriptor: Equatable {
    /// Returns the left and right steps from this root to the destination.
    /// The root has an empty path. A vertex outside this tree returns nil.
    /// - Complexity: O(depth + 1) time and space with constant-time position and parent lookups.
    @inlinable
    public func positions(to destination: VertexDescriptor) -> [BinaryChildPosition]? {
        guard !hasRunOut, let path = path(to: destination), !hasRunOut else { return nil }
        var result: [BinaryChildPosition] = []
        result.reserveCapacity(path.edges.count)
        for edge in path.edges {
            guard !hasRunOut, let step = position(of: edge) else { return nil }
            result.append(step)
        }
        return hasRunOut ? nil : result
    }
}

extension RootedForest where Self: BinaryIncidenceGraph & TopologicallyOrderedGraph, VertexDescriptor: Hashable {
    /// Folds each subtree from its vertex and its completed left and right values.
    ///
    /// Vacant positions contribute nil. The closure runs once per vertex in
    /// reverse topological order, independently of sibling iteration order.
    /// - Complexity: O(V) expected time and space with constant-time callbacks and position lookups.
    @inlinable
    public func subtreeValues<Value>(
        _ combine: (VertexDescriptor, Value?, Value?) throws -> Value
    ) rethrows -> [VertexDescriptor: Value] {
        var values: [VertexDescriptor: Value] = [:]
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return [:] }
        for vertex in cancellation.elements(topologicalOrder.reversed()) {
            let pair = binaryEdges(of: vertex)
            guard !cancellation.hasRunOut else { return [:] }
            let left = binaryNeighbor(along: pair.left).flatMap { values[$0] }
            guard !cancellation.hasRunOut else { return [:] }
            let right = binaryNeighbor(along: pair.right).flatMap { values[$0] }
            guard !cancellation.hasRunOut else { return [:] }
            let value = try combine(vertex, left, right)
            guard !cancellation.hasRunOut else { return [:] }
            values.updateValue(value, forKey: vertex)
        }
        return cancellation.hasRunOut ? [:] : values
    }
}
