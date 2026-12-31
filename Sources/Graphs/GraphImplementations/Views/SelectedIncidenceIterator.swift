// When a row feeds another selection, carry the far endpoint alongside
// the incidence that passed. This value lives only for the current pull.
@usableFromInline
protocol SelectedIncidenceIterator: IteratorProtocol {
    associatedtype Vertex
    mutating func nextNeighbor() -> Vertex?
    mutating func nextIncidence() -> (edge: Element, other: Vertex?)?
}

extension IncidenceVertices {
    // A client can borrow a filtered row while giving its edges different
    // endpoints. Only a built-in selection can supply this shortcut.
    @inlinable
    static func selectedNeighbor<G: Graph>(in graph: G.Type) -> Neighbor? {
        guard let iterator = Row.Iterator.self as? any SelectedIncidenceIterator.Type,
            hasSelectedEndpoints(G.self)
        else { return nil }

        func reader<I: SelectedIncidenceIterator>(for _: I.Type) -> Neighbor? {
            let read: (inout I?) -> I.Vertex? = { $0?.nextNeighbor() }
            return read as? Neighbor
        }
        return reader(for: iterator)
    }
}

@usableFromInline
func hasSelectedEndpoints<G: Graph>(_: G.Type) -> Bool { G.self is any SelectedEndpoints.Type }

// A cancellation boundary preserves both the row direction and its endpoint.
// Forward the same pull whether the consumer is another filter or a neighbor query.
extension CancellableGraphView.Elements.Iterator: SelectedIncidenceIterator where Source.Iterator: SelectedIncidenceIterator {
    @inlinable
    mutating func nextNeighbor() -> Source.Iterator.Vertex? {
        checkedNext { $0?.nextNeighbor() }
    }

    @inlinable
    mutating func nextIncidence() -> (edge: Source.Element, other: Source.Iterator.Vertex?)? {
        checkedNext { $0?.nextIncidence() }
    }
}

extension FilteredGraphView.OutgoingEdges.Iterator: SelectedIncidenceIterator {
    @usableFromInline
    typealias Read = (inout Base.OutgoingEdges.Iterator?) -> (edge: Base.EdgeDescriptor, other: Base.VertexDescriptor?)?

    @inlinable
    static func selectedReader() -> Read? {
        // Only built-in selections preserve the meaning of the iterator's
        // endpoint. A custom graph can reuse the same row with different endpoints.
        guard hasSelectedEndpoints(Base.self),
            let nested = Base.OutgoingEdges.Iterator.self as? any SelectedIncidenceIterator.Type
        else { return nil }

        func reader<I: SelectedIncidenceIterator>(for _: I.Type) -> Read? {
            let read: (inout I?) -> (edge: I.Element, other: I.Vertex?)? = { $0?.nextIncidence() }
            return read as? Read
        }
        return reader(for: nested)
    }

    // A vertex filter already resolved the far endpoint. An edge-only
    // filter may defer that lookup until its edge has passed.
    @inlinable
    mutating func nextNeighbor() -> Base.VertexDescriptor? {
        while let step = nextIncidence() {
            if let end = step.other ?? base.destination(of: step.edge) { return end }
        }
        return nil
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
            // A chained edge predicate has already checked both endpoints.
            if let retainedEndpoints {
                guard let pair = retainedEndpoints(edge), !cancellation.hasRunOut else { continue }
                let end = incoming ? pair.source : pair.destination
                guard vertexOk?(end) ?? true, !cancellation.hasRunOut else { continue }
                return (edge, end)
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
