extension TopologicallyOrderedGraph {
    // Every predecessor has had its turn before the first read of a final label.
    // A missing label skips the row. Returning false rejects the whole pass.
    @inlinable
    func topologicalPass<State, Label>(
        in state: inout State,
        label: (inout State, VertexDescriptor) -> Label?,
        send: (inout State, Label, EdgeDescriptor, VertexDescriptor) throws -> Bool
    ) rethrows -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        for vertex in cancellation.elements(topologicalOrder) {
            guard let value = label(&state, vertex) else { continue }
            guard !cancellation.hasRunOut else { return false }
            for edge in cancellation.elements(outgoingEdges(of: vertex)) {
                guard let next = destination(of: edge), !cancellation.hasRunOut else { return false }
                guard try send(&state, value, edge, next) else { return false }
            }
        }
        return !cancellation.hasRunOut
    }
}
