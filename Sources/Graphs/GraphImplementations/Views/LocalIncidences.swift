// A local query needs both projections of just one vertex. A filter may
// hide opposite incidences independently even when the input row is shared.
@usableFromInline
typealias ReadIncidences<Edge> = (Bool, GraphCancellation) -> [Edge]

extension BidirectionalGraph {
    @usableFromInline
    func localRows(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor>? {
        guard Self.self is any UndirectedIncidenceGraph.Type,
            !(Self.self is any RepeatableIncidenceRows.Type)
        else { return nil }

        func indexed<G: PairedIncidenceSource>(_ graph: G) -> ReadIncidences<EdgeDescriptor>? {
            guard let key = vertex as? G.VertexDescriptor else { return nil }
            return graph.reader(at: key, needsLookup: false).read as? ReadIncidences<EdgeDescriptor>
        }
        func local<G: LocalIncidenceSource>(_ graph: G) -> ReadIncidences<EdgeDescriptor>? {
            guard let key = vertex as? G.VertexDescriptor else { return nil }
            return graph.localReader(at: key) as? ReadIncidences<EdgeDescriptor>
        }
        if let source = self as? any PairedIncidenceSource { return indexed(source) }
        if let source = self as? any LocalIncidenceSource { return local(source) }
        return nil
    }

    // Return false for independent rows so ordinary graphs can keep using
    // their specialized successor and predecessor sequences.
    @usableFromInline
    func visitPairedNeighbors(of vertex: VertexDescriptor, _ visit: (VertexDescriptor) -> Void) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return true }
        if Self.self is any ReversibleIncidenceRows.Type {
            cancellation.forEach(successors(of: vertex), visit)
            return true
        }
        guard let read = localRows(at: vertex) else { return false }
        cancellation.forEach(read(false, cancellation)) { edge in
            if let other = destination(of: edge), !cancellation.hasRunOut { visit(other) }
        }
        cancellation.forEach(read(true, cancellation)) { edge in
            if let other = source(of: edge), !cancellation.hasRunOut { visit(other) }
        }
        return true
    }
}

// Without hashable descriptors there is no vertex index. Keep one row in
// the query itself and let each layer project it in its own direction.
private protocol LocalIncidenceSource: BidirectionalGraph {
    func localReader(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor>
}

extension UndirectedGraphView: LocalIncidenceSource {
    fileprivate func localReader(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor> {
        reversibleProjection(at: vertex)
    }
}

extension IncidenceGraph where EdgeDescriptor: OrientedIncidence {
    func reversibleProjection(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor> {
        var row: [EdgeDescriptor]?
        return { incoming, cancellation in
            let edges = row ?? cancellation.collected(outgoingEdges(of: vertex))
            guard !cancellation.hasRunOut else { return [] }
            row = edges
            return incoming ? edges.map(\.opposite) : edges
        }
    }
}

extension FilteredGraphView: LocalIncidenceSource where Base: LocalIncidenceSource {
    fileprivate func localReader(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor> {
        let read = base.localReader(at: vertex)
        var view = self
        view.inputs = Inputs()
        view.inputs?.paired = .init(
            outgoing: { _, policy in read(false, policy).lazy.map(unchangedIncidence) },
            incoming: { _, policy in read(true, policy).lazy.map(unchangedIncidence) }
        )
        return view.filteredProjection(at: vertex)
    }
}

extension ReversedGraphView: LocalIncidenceSource where Base: LocalIncidenceSource {
    fileprivate func localReader(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor> {
        let read = base.localReader(at: vertex)
        return { incoming, cancellation in read(!incoming, cancellation) }
    }
}

extension OrderedIncidences: LocalIncidenceSource where Base: LocalIncidenceSource {
    fileprivate func localReader(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor> {
        sortedProjection(base.localReader(at: vertex))
    }
}

extension OrderedIncidences {
    func sortedProjection(_ read: @escaping ReadIncidences<EdgeDescriptor>) -> ReadIncidences<EdgeDescriptor> {
        return { incoming, cancellation in
            var row = read(incoming, cancellation)
            if !incoming { sort(&row, cancellation) }
            return row
        }
    }
}

private protocol ForwardingLocalRows: LocalIncidenceSource {
    associatedtype Base: LocalIncidenceSource where Base.VertexDescriptor == VertexDescriptor, Base.EdgeDescriptor == EdgeDescriptor
    var base: Base { get }
}

extension ForwardingLocalRows {
    fileprivate func localReader(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor> {
        base.localReader(at: vertex)
    }
}

extension CancellableGraphView: ForwardingLocalRows, LocalIncidenceSource where Base: LocalIncidenceSource {
    fileprivate func localReader(at vertex: VertexDescriptor) -> ReadIncidences<EdgeDescriptor> {
        readingBase.localReader(at: vertex)
    }
}

extension ComputedEdgePropertyGraph: ForwardingLocalRows, LocalIncidenceSource where Base: LocalIncidenceSource {}
extension ComputedVertexPropertyGraph: ForwardingLocalRows, LocalIncidenceSource where Base: LocalIncidenceSource {}
