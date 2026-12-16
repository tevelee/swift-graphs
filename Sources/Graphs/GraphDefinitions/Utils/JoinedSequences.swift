/// Traverses the two sides of a graph in order without materializing either one.
@usableFromInline
struct JoinedSequences<First: Sequence, Second: Sequence>: Sequence where First.Element == Second.Element {
    @usableFromInline let first: First
    @usableFromInline let second: Second

    @inlinable init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }

    @inlinable func makeIterator() -> Iterator { Iterator(self) }

    @usableFromInline
    struct Iterator: IteratorProtocol {
        @usableFromInline var first: First.Iterator
        @usableFromInline var second: Second.Iterator
        @usableFromInline var readingFirst = true

        @inlinable init(_ sequences: JoinedSequences) {
            first = sequences.first.makeIterator()
            second = sequences.second.makeIterator()
        }

        @inlinable mutating func next() -> First.Element? {
            if readingFirst {
                if let element = first.next() { return element }
                readingFirst = false
            }
            return second.next()
        }
    }
}
