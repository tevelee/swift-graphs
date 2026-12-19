extension TopologicallyOrderedGraph {
    // Every predecessor has had its turn before the first read of a final label.
    // A missing label skips the row. Returning false rejects the whole pass.
    @inlinable
    func topologicalPass<State, Label>(
        in state: inout State,
        rows: SearchRows<Self>? = nil,
        label: (inout State, VertexDescriptor) -> Label?,
        send: (inout State, Label, EdgeDescriptor, VertexDescriptor) throws -> Bool
    ) rethrows -> Bool {
        if let rows, SearchRows<Self>.needsReplay {
            let cancellation = GraphCancellation(Self.self)
            return try topologicalPass(
                in: &state,
                outgoing: { rows.edges(of: $0, in: self, cancellation: cancellation) },
                label: label,
                send: send
            )
        }
        return try topologicalPass(in: &state, outgoing: { outgoingEdges(of: $0) }, label: label, send: send)
    }

    @inlinable
    func topologicalPass<State, Label, Edges: Sequence<EdgeDescriptor>>(
        in state: inout State,
        outgoing: (VertexDescriptor) -> Edges,
        label: (inout State, VertexDescriptor) -> Label?,
        send: (inout State, Label, EdgeDescriptor, VertexDescriptor) throws -> Bool
    ) rethrows -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        for vertex in cancellation.elements(topologicalOrder) {
            guard let value = label(&state, vertex) else { continue }
            guard !cancellation.hasRunOut else { return false }
            for edge in cancellation.elements(outgoing(vertex)) {
                guard let next = destination(of: edge), !cancellation.hasRunOut else { return false }
                guard try send(&state, value, edge, next) else { return false }
            }
        }
        return !cancellation.hasRunOut
    }
}
