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

    // A public cancellation iterator drops the element that cancelled the
    // task. A cache needs to save it first. Its reader checks cancellation
    // before each pull and before passing the element to the client.
    static func retainedIterator<Edges: Sequence>(_ edges: Edges) -> AnyIterator<Iterator.Element>? where Edges.Iterator == Iterator {
        func cursor<Row: Sequence>(_ row: Row) -> AnyIterator<Iterator.Element>? {
            // The provider may have cancelled while handing out its only
            // sequence. Open that sequence on the first active pull.
            var pending: Row? = row
            var iterator: Row.Iterator?
            return AnyIterator<Row.Element> {
                if let source = pending {
                    iterator = source.makeIterator()
                    pending = nil
                    guard !Task.isCancelled else { return nil }
                }
                let edge = iterator?.next()
                if edge == nil { iterator = nil }
                return edge
            } as? AnyIterator<Iterator.Element>
        }
        guard let checked = edges as? any CheckedIncidenceRow, let source = checked.underlyingRow as? any Sequence else { return nil }
        return cursor(source)
    }

    static func memoizing<Edges: Sequence>(_ edges: Edges) -> IncidencePrefix where Edges.Iterator == Iterator {
        if let raw = retainedIterator(edges) { return IncidencePrefix(projected: raw) }
        return IncidencePrefix(edges: edges)
    }

    // A view that shares its raw cursor across directions may supply a
    // different iterator after its predicates have been applied.
    @usableFromInline var projected: AnyIterator<Iterator.Element>?

    init(projected: AnyIterator<Iterator.Element>) { self.projected = projected }

    @inlinable func element(at index: Int) -> Iterator.Element? {
        if index < values.count { return values[index] }
        guard let edge = iterator?.next() ?? projected?.next() else {
            // An interrupted cursor can still own the next element.
            if projected != nil, Task.isCancelled { return nil }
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

extension FilteredGraphView where VertexDescriptor: Hashable {
    // Replay the prefix seen so far. Only paired rows use the opposite orientation.
    func retainPrefixes(singleRow: Bool, opposite: @escaping (EdgeDescriptor) -> EdgeDescriptor) {
        var rows = IncidencePrefixes<VertexDescriptor, Base.OutgoingEdges.Iterator>(singleRow: singleRow)
        inputs?.prefix = { [base, cancellation] vertex, incoming, _ in
            let row = rows[vertex] ?? IncidencePrefix.memoizing(base.outgoingEdges(of: vertex))
            // The raw cursor can resume even if the provider cancelled
            // during setup. Never retain a cancelled wrapper.
            if row.projected != nil || !cancellation.hasRunOut { rows[vertex] = row }
            guard !cancellation.hasRunOut else { return { _ in nil } }
            if !incoming && !cancellation.enabled { return row.element }
            return { index in
                let edge = row.element(at: index)
                guard !cancellation.hasRunOut else {
                    if row.projected == nil, rows[vertex] === row { rows[vertex] = nil }
                    return nil
                }
                return incoming ? edge.map(opposite) : edge
            }
        }
    }
}
