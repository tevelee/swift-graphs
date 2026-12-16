extension EdgeListGraph where Self: IncidenceGraph {
    /// Product rows follow outgoing incidences. Each listed undirected edge contributes
    /// two of them, including a loop. A directed list already enumerates each step.
    @inlinable var productStepCount: Int {
        isUndirected ? 2 * edgeCount : edgeCount
    }
}

/// The default traversal walks a grid of factor vertices. The public edge sequence
/// initializers also accept an explicit sequence of pairs, including repeats.
@usableFromInline
enum ProductVertexPairs<Left: Hashable, Right: Hashable>: Sequence {
    case factors([Left], [Right])
    case explicit([Pair<Left, Right>])

    @inlinable func makeIterator() -> Iterator { Iterator(pairs: self) }

    @usableFromInline
    struct Iterator: IteratorProtocol {
        @usableFromInline let pairs: ProductVertexPairs
        @usableFromInline var leftIndex = 0
        @usableFromInline var rightIndex = 0

        @inlinable init(pairs: ProductVertexPairs) {
            self.pairs = pairs
        }

        @inlinable mutating func next() -> Pair<Left, Right>? {
            switch pairs {
                case .factors(let left, let right):
                    guard leftIndex < left.count, rightIndex < right.count else { return nil }
                    let vertex = Pair(left[leftIndex], right[rightIndex])
                    rightIndex += 1
                    if rightIndex == right.count {
                        rightIndex = 0
                        leftIndex += 1
                    }
                    return vertex
                case .explicit(let vertices):
                    guard leftIndex < vertices.count else { return nil }
                    let vertex = vertices[leftIndex]
                    leftIndex += 1
                    return vertex
            }
        }
    }
}

/// Drains the current product vertex's outgoing edges before advancing to the next pair.
@usableFromInline
struct ProductEdgeIterator<Product: IncidenceGraph, Vertices: IteratorProtocol>: IteratorProtocol
where Vertices.Element == Product.VertexDescriptor {
    @usableFromInline let product: Product
    @usableFromInline var vertices: Vertices
    @usableFromInline var outgoing: Product.OutgoingEdges.Iterator?

    @inlinable init(product: Product, vertices: Vertices) {
        self.product = product
        self.vertices = vertices
    }

    @inlinable mutating func next() -> Product.EdgeDescriptor? {
        while true {
            if let edge = outgoing?.next() { return edge }
            guard let vertex = vertices.next() else { return nil }
            outgoing = product.outgoingEdges(of: vertex).makeIterator()
        }
    }
}

/// Replays the right factor's incidence row for each edge of the left factor.
/// A Sequence can be single-pass. Buffer only elements that traversal actually consumes.
@usableFromInline
struct ProductEdgeRow<Edges: Sequence> {
    @usableFromInline let edges: Edges
    @usableFromInline var iterator: Edges.Iterator?
    @usableFromInline var cache: [Edges.Element]?
    @usableFromInline var position = 0

    // Exhausting a supplied partial iterator says nothing about the whole row.
    @usableFromInline var startedAtBeginning = false
    @inlinable var knownEmpty: Bool { startedAtBeginning && position == 0 && iterator == nil }

    /// A caller constructing a partially advanced product iterator can supply the rest of its current row.
    @inlinable init(_ edges: Edges, continuing iterator: Edges.Iterator? = nil) {
        self.edges = edges
        self.iterator = iterator
    }

    @inlinable mutating func restart() {
        if edges is any Collection {
            iterator = edges.makeIterator()
        } else if cache == nil {
            cache = []
            iterator = edges.makeIterator()
        }
        startedAtBeginning = true
        position = 0
    }

    @inlinable mutating func next() -> Edges.Element? {
        if let cache, position < cache.count {
            defer { position += 1 }
            return cache[position]
        }
        guard let edge = iterator?.next() else {
            iterator = nil
            return nil
        }
        cache?.append(edge)
        position += 1
        return edge
    }
}
