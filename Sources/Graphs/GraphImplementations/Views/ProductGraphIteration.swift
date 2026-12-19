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
    @usableFromInline let cancellation = GraphCancellation(Product.self)
    @usableFromInline var vertices: Vertices
    @usableFromInline var outgoing: Product.OutgoingEdges.Iterator?

    @inlinable init(product: Product, vertices: Vertices) {
        self.product = product
        self.vertices = vertices
    }

    @inlinable mutating func next() -> Product.EdgeDescriptor? {
        while true {
            if let edge = outgoing?.next() { return edge }
            guard !cancellation.hasRunOut, let vertex = vertices.next() else { return nil }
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

    /// A caller constructing a partially advanced product iterator can supply the rest of its current row.
    @inlinable init(_ edges: Edges, continuing iterator: Edges.Iterator? = nil) {
        self.edges = edges
        self.iterator = iterator
    }

    @inlinable @inline(__always) mutating func restart() {
        if Edges.self is any Collection.Type {
            iterator = edges.makeIterator()
        } else if cache == nil {
            cache = []
            iterator = edges.makeIterator()
        }
        position = 0
    }

    @inlinable @inline(__always) mutating func next() -> Edges.Element? {
        if !(Edges.self is any Collection.Type), let cache, position < cache.count {
            defer { position += 1 }
            return cache[position]
        }
        guard let edge = iterator?.next() else {
            iterator = nil
            return nil
        }
        if !(Edges.self is any Collection.Type) {
            cache?.append(edge)
            position += 1
        }
        return edge
    }
}

@usableFromInline
enum ProductDirection {
    case outgoing, incoming

    @inlinable func neighbor<G: IncidenceGraph>(of edge: G.EdgeDescriptor, in graph: borrowing G) -> G.VertexDescriptor? {
        switch self {
            case .outgoing: graph.destination(of: edge)
            case .incoming: graph.source(of: edge)
        }
    }

    /// A saved incidence can lose its endpoint. Continue with the remaining
    /// edges, stopping immediately if the factor cancels the traversal.
    @inlinable @inline(__always)
    func nextNeighbor<G: IncidenceGraph, I: IteratorProtocol>(
        from row: inout I?,
        in graph: borrowing G,
        cancellation: GraphCancellation
    ) -> G.VertexDescriptor? where I.Element == G.EdgeDescriptor {
        while !cancellation.hasRunOut, let edge = row?.next() {
            guard !cancellation.hasRunOut else { return nil }
            if let vertex = neighbor(of: edge, in: graph), !cancellation.hasRunOut {
                return vertex
            }
        }
        row = nil
        return nil
    }
}

/// Visits simultaneous moves in left-major order. A removed edge has no
/// endpoint. Skip that edge without discarding the rest of either row.
@usableFromInline
struct TensorProductCursor<Left: Sequence, Right: Sequence, A: Hashable> {
    @usableFromInline var left: Left.Iterator?
    @usableFromInline var right: ProductEdgeRow<Right>?
    @usableFromInline var current: A?
    // Only a scan from the beginning can prove the right row has no
    // usable endpoints. A supplied iterator may start partway through it.
    @usableFromInline var checkingEmpty = false

    @inlinable init(left: Left.Iterator?, right: ProductEdgeRow<Right>? = nil, current: A? = nil) {
        self.left = left
        self.right = right
        self.current = current
    }

    @inlinable @inline(__always)
    mutating func next<G: IncidenceGraph<A, Left.Element>, H: IncidenceGraph>(
        cancellation: GraphCancellation,
        leftGraph: borrowing G,
        rightGraph: borrowing H,
        direction: ProductDirection,
        rightVertex: H.VertexDescriptor,
        rightRow: (borrowing H, H.VertexDescriptor) -> Right
    ) -> Pair<A, H.VertexDescriptor>? where H.EdgeDescriptor == Right.Element, H.VertexDescriptor: Hashable {
        while !cancellation.hasRunOut {
            if current == nil {
                guard let vertex = direction.nextNeighbor(from: &left, in: leftGraph, cancellation: cancellation) else { return nil }
                current = vertex
                // An empty left row must not consume a single-pass right
                // row that a different product vertex may still need.
                if right == nil {
                    let row = rightRow(rightGraph, rightVertex)
                    guard !cancellation.hasRunOut else { return nil }
                    right = ProductEdgeRow(row)
                }
                right?.restart()
                checkingEmpty = true
            }
            guard !cancellation.hasRunOut else { return nil }
            guard let edge = right?.next() else {
                current = nil
                if checkingEmpty {
                    left = nil
                    return nil
                }
                continue
            }
            guard !cancellation.hasRunOut else { return nil }
            if let current, let vertex = direction.neighbor(of: edge, in: rightGraph), !cancellation.hasRunOut {
                checkingEmpty = false
                return Pair(current, vertex)
            }
        }
        return nil
    }
}

/// Walks the two single-coordinate rows, then visits simultaneous moves.
/// Incoming and outgoing iterators differ only in which row and endpoint they read.
@usableFromInline
struct StrongProductCursor<Left: Sequence, Right: Sequence, A: Hashable, B: Hashable> {
    @usableFromInline enum Phase { case left, right, tensor, replay }

    @usableFromInline var phase: Phase
    @usableFromInline var left: Left.Iterator?
    @usableFromInline var right: Right.Iterator?
    @usableFromInline var tensor: TensorProductCursor<Left, Right, A>
    @usableFromInline let bufferNeighbors: Bool
    @usableFromInline var neighbors = ProductNeighbors<A, B>()

    @inlinable @inline(__always)
    init(
        leftRow: Left?,
        supplied: (right: Right, tensorLeft: Left, tensorRight: Right)?,
        cancellation: GraphCancellation
    ) {
        phase = .left
        left = cancellation.hasRunOut ? nil : leftRow?.makeIterator()
        if let supplied {
            bufferNeighbors = false
            right = cancellation.hasRunOut ? nil : supplied.right.makeIterator()
            tensor = .init(
                left: cancellation.hasRunOut ? nil : supplied.tensorLeft.makeIterator(),
                right: ProductEdgeRow(supplied.tensorRight)
            )
        } else {
            // Collections can be revisited. Single-pass rows need the neighbors
            // produced by the first two phases for the simultaneous moves.
            bufferNeighbors = !(Left.self is any Collection.Type && Right.self is any Collection.Type)
            tensor = .init(left: bufferNeighbors || cancellation.hasRunOut ? nil : leftRow?.makeIterator())
        }
    }

    @inlinable init(
        left: Left.Iterator,
        right: Right.Iterator,
        tensor: TensorProductCursor<Left, Right, A>,
        phase: Int
    ) {
        self.left = left
        self.right = right
        self.tensor = tensor
        switch phase {
            case 0: self.phase = .left
            case 1: self.phase = .right
            default: self.phase = .tensor
        }
        bufferNeighbors = false
    }

    @inlinable @inline(__always)
    mutating func next<G: IncidenceGraph<A, Left.Element>, H: IncidenceGraph<B, Right.Element>>(
        at vertex: Pair<A, B>,
        cancellation: GraphCancellation,
        leftGraph: borrowing G,
        rightGraph: borrowing H,
        direction: ProductDirection,
        rightRow: (borrowing H, B) -> Right
    ) -> Pair<A, B>? {
        guard !cancellation.hasRunOut else { return nil }
        if phase == .replay { return neighbors.next() }
        if phase == .left {
            if let neighbor = direction.nextNeighbor(from: &left, in: leftGraph, cancellation: cancellation) {
                if bufferNeighbors { neighbors.appendLeft(neighbor) }
                return Pair(neighbor, vertex.second)
            }
            if right == nil {
                guard !cancellation.hasRunOut else { return nil }
                let row = rightRow(rightGraph, vertex.second)
                right = cancellation.hasRunOut ? nil : row.makeIterator()
                if !bufferNeighbors { tensor.right = ProductEdgeRow(row) }
            }
            phase = .right
        }
        if phase == .right {
            if let neighbor = direction.nextNeighbor(from: &right, in: rightGraph, cancellation: cancellation) {
                if bufferNeighbors && neighbors.first != nil { neighbors.right.append(neighbor) }
                return Pair(vertex.first, neighbor)
            }
            guard !cancellation.hasRunOut else { return nil }
            if bufferNeighbors {
                phase = .replay
                return neighbors.next()
            }
            phase = .tensor
        }
        return tensor.next(
            cancellation: cancellation,
            leftGraph: leftGraph,
            rightGraph: rightGraph,
            direction: direction,
            rightVertex: vertex.second,
            rightRow: rightRow
        )
    }
}

/// Stores the neighbors already emitted as single-coordinate moves. Keeping the
/// first neighbor inline avoids allocating a buffer to answer a one-edge query.
@usableFromInline
struct ProductNeighbors<Left: Hashable, Right: Hashable> {
    @usableFromInline var first: Left?
    @usableFromInline var left: [Left] = []
    @usableFromInline var right: [Right] = []
    @usableFromInline var leftIndex = 0
    @usableFromInline var rightIndex = 0

    @inlinable init() {}

    @inlinable mutating func appendLeft(_ vertex: Left) {
        if first == nil { first = vertex } else { left.append(vertex) }
    }

    @inlinable mutating func next() -> Pair<Left, Right>? {
        guard let first, leftIndex <= left.count, rightIndex < right.count else { return nil }
        let pair = Pair(leftIndex == 0 ? first : left[leftIndex - 1], right[rightIndex])
        rightIndex += 1
        if rightIndex == right.count {
            rightIndex = 0
            leftIndex += 1
        }
        return pair
    }
}
