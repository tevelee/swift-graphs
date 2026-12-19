// When a row feeds another selection, carry the far endpoint alongside
// the incidence that passed. This value lives only for the current pull.
private protocol SelectedIncidenceIterator: IteratorProtocol {
    associatedtype Vertex
    mutating func nextIncidence() -> (edge: Element, other: Vertex?)?
}

extension FilteredGraphView.OutgoingEdges.Iterator: SelectedIncidenceIterator {
    @usableFromInline
    typealias Read = (inout Base.OutgoingEdges.Iterator?) -> (edge: Base.EdgeDescriptor, other: Base.VertexDescriptor?)?

    @usableFromInline
    static func selectedReader() -> Read? {
        // Only built-in selections preserve the meaning of the iterator's
        // endpoint. A custom graph can reuse the same row with different endpoints.
        guard Base.self is any SelectedEndpoints.Type,
            let nested = Base.OutgoingEdges.Iterator.self as? any SelectedIncidenceIterator.Type
        else { return nil }

        func reader<I: SelectedIncidenceIterator>(for _: I.Type) -> Read? {
            let read: (inout I?) -> (edge: I.Element, other: I.Vertex?)? = { $0?.nextIncidence() }
            return read as? Read
        }
        return reader(for: nested)
    }

    // Keep the generic endpoint tuple off the stack for ordinary rows.
    @usableFromInline
    mutating func nextSelectedEdge() -> Base.EdgeDescriptor? {
        nextIncidence()?.edge
    }

    @inlinable
    mutating func nextIncidence() -> (edge: Base.EdgeDescriptor, other: Base.VertexDescriptor?)? {
        while !cancellation.hasRunOut {
            let edge: Base.EdgeDescriptor
            let other: Base.VertexDescriptor?
            if let readSelected {
                guard let input = readSelected(&baseIterator), !cancellation.hasRunOut else { return nil }
                (edge, other) = input
            } else {
                guard let input = nextInput() else { return nil }
                edge = input
                other = nil
            }
            guard edgeOk(edge), !cancellation.hasRunOut else { continue }
            guard let vertexOk else { return (edge, other) }
            guard let end = other ?? base.destination(of: edge), !cancellation.hasRunOut,
                vertexOk(end), !cancellation.hasRunOut
            else { continue }
            return (edge, end)
        }
        return nil
    }
}
