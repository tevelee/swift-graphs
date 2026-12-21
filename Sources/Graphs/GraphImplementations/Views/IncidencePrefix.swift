// Each scan requests consecutive positions starting at zero. The
// underlying input owns the buffer, so stream the visible edges.
func streamIncidences<Row: Sequence>(_ row: Row) -> (Int) -> Row.Element? {
    var iterator = row.makeIterator()
    return { _ in iterator.next() }
}

// A cursor at the front of the buffer advances the producer for all readers.
@usableFromInline
final class IncidencePrefix<Iterator: IteratorProtocol> {
    @usableFromInline var iterator: Iterator?
    @usableFromInline var values: [Iterator.Element] = []

    @inlinable init(_ iterator: Iterator) { self.iterator = iterator }

    init(values: [Iterator.Element]) { self.values = values }

    // A provider can return an array just once. Retain its existing storage
    // instead of copying each descriptor into a second buffer.
    @inlinable init<Edges: Sequence>(edges: Edges) where Edges.Iterator == Iterator {
        if let stored = edges as? [Iterator.Element] {
            values = stored
        } else {
            iterator = edges.makeIterator()
        }
    }

    // A view that shares its raw cursor across directions may supply a
    // different iterator after its predicates have been applied.
    @usableFromInline var projected: AnyIterator<Iterator.Element>?

    init(projected: AnyIterator<Iterator.Element>) { self.projected = projected }

    @inlinable func element(at index: Int) -> Iterator.Element? {
        if index < values.count { return values[index] }
        guard let edge = iterator?.next() ?? projected?.next() else {
            projected = nil
            iterator = nil
            return nil
        }
        values.append(edge)
        return edge
    }
}

// A memoized reader belongs to one vertex. Only a symmetry scan shares
// its cursors across vertices and needs to index them by source.
struct IncidencePrefixes<Vertex: Hashable, Iterator: IteratorProtocol> {
    typealias Prefix = IncidencePrefix<Iterator>
    private let singleRow: Bool
    private var local: Prefix?
    private var rows: [Vertex: Prefix] = [:]

    init(singleRow: Bool) { self.singleRow = singleRow }

    subscript(vertex: Vertex) -> Prefix? {
        get { singleRow ? local : rows[vertex] }
        set {
            if singleRow { local = newValue } else { rows[vertex] = newValue }
        }
    }
}

extension FilteredGraphView.OutgoingEdges {
    // The paired cursor already owns the raw row. A full, uninterrupted
    // read can drain it without selecting an input again for each edge.
    func collected() -> [Base.EdgeDescriptor] {
        let policy = GraphCancellation(Base.self)
        guard !policy.enabled, let prefix = inputs?.prefix else { return Array(self) }
        guard includesSource else { return [] }
        let read = prefix(vertex, incoming, policy)
        var edges: [Base.EdgeDescriptor] = []
        var position = 0
        while let edge = read(position) {
            position += 1
            if Self.accepts(edge, in: base, edgeOk: edgeOk, vertexOk: vertexOk, cancellation: GraphCancellation(enabled: false)) {
                edges.append(edge)
            }
        }
        return edges
    }
}
