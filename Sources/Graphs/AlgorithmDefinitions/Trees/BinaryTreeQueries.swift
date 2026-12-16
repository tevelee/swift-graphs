extension RootedTree where Self: BinaryIncidenceGraph {
    /// Visits the left subtree, the vertex and the right subtree, lazily.
    ///
    /// Each iterator uses O(height) space and reads each pair of positions
    /// once. An infinite left descent has no first vertex. Index through a
    /// finite depth before traversing such a tree.
    public func inorder() -> some Sequence<VertexDescriptor> {
        typealias Frame = (vertex: VertexDescriptor, right: EdgeDescriptor?)
        let stack: [Frame] = []
        return sequence(state: (next: Optional(root), stack: stack)) { state -> VertexDescriptor? in
            while let vertex = state.next {
                guard !hasRunOut else { return nil }
                let pair = binaryEdges(of: vertex)
                state.stack.append((vertex, pair.right))
                state.next = pair.left.flatMap(destination)
            }
            guard !hasRunOut, let frame = state.stack.popLast() else { return nil }
            state.next = frame.right.flatMap(destination)
            return frame.vertex
        }
    }
}
