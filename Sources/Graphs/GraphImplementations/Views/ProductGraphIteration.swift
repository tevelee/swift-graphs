#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    /// A product may have two ordinary factors. Either can opt into cancellation.
    @usableFromInline
    protocol TaskCancellationProduct: TaskCancellableGraph {
        associatedtype Left: Graph
        associatedtype Right: Graph
        var left: Left { get }
        var right: Right { get }
    }

    extension TaskCancellationProduct {
        @inlinable static var checksTaskCancellation: Bool {
            GraphCancellation(Left.self).enabled || GraphCancellation(Right.self).enabled
        }

        /// The other factor may be the one that opted into cancellation.
        @inlinable static func factorVertices<G: VertexListGraph>(_ graph: G) -> [G.VertexDescriptor] {
            guard checksTaskCancellation else { return Array(graph.vertices()) }
            // The sequence stops pulling immediately, but Array still holds
            // the prefix. Never expose those pairs to a later reader.
            let policy = GraphCancellation(enabled: true)
            return policy.checkedRead(Array(CancellableGraphView(base: graph).vertices())) ?? []
        }
    }

    extension TaskCancellationProduct where Self: Graph, Left: VertexListGraph, Right: VertexListGraph {
        // A product with either factor empty has no vertices. Check that the
        // left listing has a first element before buffering the right one.
        @inlinable
        func vertexLists() -> (left: [Left.VertexDescriptor], right: [Right.VertexDescriptor]) {
            func collect<S: Sequence>(_ listing: S) -> ([Left.VertexDescriptor], [Right.VertexDescriptor])
            where S.Element == Left.VertexDescriptor {
                // Collections can check emptiness without consuming a vertex.
                if let collection = listing as? any Collection {
                    guard !collection.isEmpty else { return ([], []) }
                    let other = Self.factorVertices(right)
                    return (other.isEmpty ? [] : Array(listing), other)
                }

                // Keep the first element and the same iterator for single-pass inputs.
                var iterator = listing.makeIterator()
                guard let first = iterator.next() else { return ([], []) }
                let other = Self.factorVertices(right)
                guard !other.isEmpty else { return ([], []) }
                var vertices = [first]
                while let vertex = iterator.next() { vertices.append(vertex) }
                return hasRunOut ? ([], []) : (vertices, other)
            }

            if Self.checksTaskCancellation { return collect(CancellableGraphView(base: left).vertices()) }
            return collect(left.vertices())
        }
    }

    extension GraphCancellation {
        /// Each undirected edge contributes two outgoing incidences, including a loop.
        /// Checking whether both are visible can itself invoke a filter.
        @inlinable func productStepCount<G: EdgeListGraph & IncidenceGraph>(_ factor: G) -> Int? {
            guard !hasRunOut else { return nil }
            let paired = factor.isUndirected
            guard let count = readCount(factor.edgeCount) else { return nil }
            return paired ? 2 * count : count
        }
    }

    /// The default traversal walks a grid of factor vertices. The public edge sequence
    /// initializers also accept an explicit sequence of pairs, including repeats.
    @usableFromInline
    enum ProductVertexPairs<Left: Hashable, Right: Hashable>: Sequence {
        case factors([Left], [Right])
        case explicit([Pair<Left, Right>])

        @inlinable func makeIterator() -> Iterator { Iterator(pairs: self) }

        // A vertex belongs to the product exactly when both coordinates belong
        // to their factors. Explicit edge inputs can contain an arbitrary subset.
        @inlinable
        func containsPair(_ vertex: Pair<Left, Right>, cancellation: GraphCancellation) -> Bool? {
            guard case .factors(let left, let right) = self else { return nil }
            guard !left.isEmpty, !right.isEmpty else { return false }
            if !cancellation.enabled {
                return left.contains(vertex.first) && right.contains(vertex.second)
            }
            return cancellation.elements(left).contains(vertex.first)
                && cancellation.elements(right).contains(vertex.second)
                && !cancellation.hasRunOut
        }

        @usableFromInline
        struct Iterator: IteratorProtocol {
            @usableFromInline let pairs: ProductVertexPairs
            @usableFromInline var leftIndex = 0
            @usableFromInline var rightIndex = 0

            @inlinable init(pairs: ProductVertexPairs) {
                self.pairs = pairs
            }

            // A cancelled task ends this cursor even if a different task advances it later.
            @inlinable mutating func next(unlessCancelled cancellation: GraphCancellation) -> Pair<Left, Right>? {
                if cancellation.hasRunOut { self = .init(pairs: .explicit([])) }
                return next()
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

    // A vertex listing keeps only the two arrays of descriptors or an explicit list of pairs.
    extension ProductVertexPairs: Sendable where Left: Sendable, Right: Sendable {}
    extension ProductVertexPairs.Iterator: Sendable where Left: Sendable, Right: Sendable {}

    /// Drains the current product vertex's outgoing edges before advancing to the next pair.
    @usableFromInline
    struct ProductEdgeIterator<Product: IncidenceGraph, Vertices: IteratorProtocol>: IteratorProtocol
    where Vertices.Element == Product.VertexDescriptor {
        @usableFromInline let product: Product
        @usableFromInline let cancellation = GraphCancellation(Product.self)
        @usableFromInline var vertices: Vertices?
        @usableFromInline var outgoing: Product.OutgoingEdges.Iterator?

        @inlinable init(product: Product, vertices: Vertices) {
            self.product = product
            self.vertices = cancellation.hasRunOut ? nil : vertices
        }

        @inlinable mutating func next() -> Product.EdgeDescriptor? {
            while true {
                if let edge = outgoing?.next() { return edge }
                guard !cancellation.hasRunOut, let vertex = vertices?.next() else {
                    outgoing = nil
                    vertices = nil
                    return nil
                }
                outgoing = product.outgoingEdges(of: vertex).makeIterator()
            }
        }
    }

    extension GraphCancellation {
        // A provider or iterator factory may cancel the current task. A later
        // reader must see a stopped cursor even if its own task is active.
        @inlinable func productIterator<Row: Sequence>(_ row: Row?) -> Row.Iterator? {
            guard let row else { return nil }
            return checkedRead(row.makeIterator())
        }
    }

    /// Replays the right factor's incidence row for each edge of the left factor.
    /// A Sequence can be single-pass. Buffer only elements that traversal actually consumes.
    @usableFromInline
    struct ProductEdgeRow<Edges: Sequence>: IteratorProtocol {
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
        /// Keep a replayable row after exhaustion so the next left move can restart it.
        @inlinable @inline(__always)
        func nextNeighbor<G: IncidenceGraph, I: IteratorProtocol>(
            from row: inout I?,
            in graph: borrowing G,
            cancellation: GraphCancellation,
            retainingRow: Bool = false
        ) -> G.VertexDescriptor? where I.Element == G.EdgeDescriptor {
            while !cancellation.hasRunOut, let edge = row?.next() {
                guard !cancellation.hasRunOut else { break }
                if let vertex = neighbor(of: edge, in: graph), !cancellation.hasRunOut {
                    return vertex
                }
            }
            if !retainingRow { row = nil }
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
            if let current,
                let vertex = direction.nextNeighbor(from: &right, in: rightGraph, cancellation: cancellation, retainingRow: true)
            {
                return Pair(current, vertex)
            }
            self.current = nil
            guard let next = direction.nextNeighbor(from: &left, in: leftGraph, cancellation: cancellation) else { return nil }

            // An empty left row must leave a single-pass right row untouched.
            if right == nil {
                let row = rightRow(rightGraph, rightVertex)
                guard !cancellation.hasRunOut else {
                    self = .init(left: nil)
                    return nil
                }
                right = ProductEdgeRow(row)
            }
            right?.restart()
            // Only a scan from the beginning can rule out every remaining pair.
            guard let vertex = direction.nextNeighbor(from: &right, in: rightGraph, cancellation: cancellation, retainingRow: true) else {
                left = nil
                return nil
            }
            current = next
            return Pair(next, vertex)
        }
    }

    /// Walks the two single-coordinate rows, then visits simultaneous moves.
    /// Incoming and outgoing iterators differ only in which row and endpoint they read.
    @usableFromInline
    struct StrongProductCursor<Left: Sequence, Right: Sequence, A: Hashable, B: Hashable> {
        @usableFromInline enum Phase { case left, right, tensor, replay, finished }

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
            left = cancellation.productIterator(leftRow)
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
                tensor = .init(left: bufferNeighbors ? nil : cancellation.productIterator(leftRow))
            }
            phase = left == nil || cancellation.hasRunOut ? .finished : .left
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
            // A single-pass input already supplied the neighbors for every pair.
            if phase != .tensor {
                guard phase != .finished, !cancellation.hasRunOut else { return finish() }
                if phase == .replay { return neighbors.next() }
                if phase == .left {
                    if let neighbor = direction.nextNeighbor(from: &left, in: leftGraph, cancellation: cancellation) {
                        if bufferNeighbors { neighbors.appendLeft(neighbor) }
                        return Pair(neighbor, vertex.second)
                    }
                    if right == nil {
                        guard !cancellation.hasRunOut else { return finish() }
                        let row = rightRow(rightGraph, vertex.second)
                        right = cancellation.hasRunOut ? nil : row.makeIterator()
                        if !bufferNeighbors { tensor.right = ProductEdgeRow(row) }
                    }
                    phase = .right
                }
                if let neighbor = direction.nextNeighbor(from: &right, in: rightGraph, cancellation: cancellation) {
                    if bufferNeighbors && neighbors.current != nil { neighbors.right.append(neighbor) }
                    return Pair(vertex.first, neighbor)
                }
                guard !cancellation.hasRunOut else { return finish() }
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

        @inlinable mutating func finish() -> Pair<A, B>? {
            phase = .finished
            return nil
        }
    }

    /// Stores the neighbors already emitted as single-coordinate moves. Keeping the
    /// first neighbor inline avoids allocating a buffer to answer a one-edge query.
    @usableFromInline
    struct ProductNeighbors<Left: Hashable, Right: Hashable> {
        @usableFromInline var current: Left?
        @usableFromInline var left: [Left] = []
        @usableFromInline var right: [Right] = []
        @usableFromInline var leftIndex = 0
        @usableFromInline var rightIndex = 0

        @inlinable init() {}

        @inlinable mutating func appendLeft(_ vertex: Left) {
            if current == nil { current = vertex } else { left.append(vertex) }
        }

        @inlinable mutating func next() -> Pair<Left, Right>? {
            guard let current, rightIndex < right.count else { return nil }
            let pair = Pair(current, right[rightIndex])
            rightIndex += 1
            if rightIndex == right.count {
                rightIndex = 0
                self.current = leftIndex < left.count ? left[leftIndex] : nil
                leftIndex += 1
            }
            return pair
        }
    }
#endif
