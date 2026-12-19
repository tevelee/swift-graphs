// A cursor at the front of the buffer advances the producer for all readers.
@usableFromInline
final class IncidencePrefix<Iterator: IteratorProtocol> {
    @usableFromInline var iterator: Iterator?
    @usableFromInline var values: [Iterator.Element] = []

    @inlinable init(_ iterator: Iterator) { self.iterator = iterator }

    // A provider can return an array just once. Retain its existing storage
    // instead of copying each descriptor into a second buffer.
    @inlinable init<Edges: Sequence>(edges: Edges) where Edges.Iterator == Iterator {
        if let stored = edges as? [Iterator.Element] {
            values = stored
        } else {
            iterator = edges.makeIterator()
        }
    }

    @inlinable func element(at index: Int) -> Iterator.Element? {
        if index < values.count { return values[index] }
        guard let edge = iterator?.next() else {
            iterator = nil
            return nil
        }
        values.append(edge)
        return edge
    }
}
