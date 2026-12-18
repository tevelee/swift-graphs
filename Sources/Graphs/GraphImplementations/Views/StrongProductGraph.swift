/// A lazy view of the strong product of two graphs (G ⊠ H).
///
/// Two vertices (u₁,v₁) and (u₂,v₂) are connected by a directed edge iff
/// a factor edge moves either coordinate independently, or two factor edges move both coordinates together.
/// The product emits one incidence for each such choice, including parallel edges and self-loops.
/// On simple loopless graphs this equals the union of Cartesian and tensor product edges.
///
/// Each incidence iterator requests at most one row per factor, reading the right row only
/// after the left moves run out. When both rows are collections, it can
/// iterate them again for simultaneous moves. Otherwise it saves the neighbors as it consumes
/// each row, using space linear in the two degrees.
/// Vertex count = G.vertexCount × H.vertexCount.
/// Edge count   = G.edgeCount × H.vertexCount + H.edgeCount × G.vertexCount + G.edgeCount × H.edgeCount.
public struct StrongProductGraph<G: IncidenceGraph, H: IncidenceGraph>: Graph
where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable {
    /// The vertex descriptor is a pair of vertex descriptors from the two factor graphs.
    public typealias VertexDescriptor = Pair<G.VertexDescriptor, H.VertexDescriptor>
    /// The edge descriptor is a simple edge between product vertices.
    public typealias EdgeDescriptor = SimpleEdge<VertexDescriptor>

    // Resolve the opt-in once, even when a search opens many rows.
    @usableFromInline let cancellation: GraphCancellation
    @usableFromInline let left: G
    @usableFromInline let right: H

    /// Creates a new strong product graph from two factor graphs.
    ///
    /// - Parameters:
    ///   - left: The first factor graph (G)
    ///   - right: The second factor graph (H)
    @inlinable
    public init(left: G, right: H) {
        self.cancellation = GraphCancellation(Self.self)
        self.left = left
        self.right = right
    }
}

// MARK: - VertexListGraph

extension StrongProductGraph: VertexListGraph where G: VertexListGraph, H: VertexListGraph {
    /// A sequence of all vertices in the strong product graph.
    public struct Vertices: Sequence {
        @usableFromInline let pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>

        @inlinable
        public init(leftVertices: [G.VertexDescriptor], rightVertices: [H.VertexDescriptor]) {
            pairs = .factors(leftVertices, rightVertices)
        }

        /// Creates an iterator over all product vertices.
        @inlinable public func makeIterator() -> Iterator { Iterator(cursor: pairs.makeIterator()) }

        /// An iterator that yields every vertex pair in factor order.
        public struct Iterator: IteratorProtocol {
            @usableFromInline let cancellation = GraphCancellation(StrongProductGraph.self)
            @usableFromInline var cursor: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator

            @inlinable init(cursor: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator) {
                self.cursor = cursor
            }

            @inlinable
            public init(leftVertices: [G.VertexDescriptor], rightVertices: [H.VertexDescriptor]) {
                cursor = ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.factors(leftVertices, rightVertices).makeIterator()
            }

            @inlinable public mutating func next() -> VertexDescriptor? { cancellation.hasRunOut ? nil : cursor.next() }
        }
    }

    /// Returns a sequence of all vertices in the strong product.
    @inlinable
    public func vertices() -> Vertices {
        Vertices(leftVertices: Self.factorVertices(left), rightVertices: Self.factorVertices(right))
    }

    /// The total number of vertices, equal to |V(G)| × |V(H)|.
    @inlinable public var vertexCount: Int { left.vertexCount * right.vertexCount }
}

// MARK: - IncidenceGraph

extension StrongProductGraph: IncidenceGraph {
    /// A sequence of outgoing edges from a vertex in the strong product graph.
    ///
    /// Emits edges in three phases:
    /// - Phase 0 (Cartesian-G): left component moves, right fixed.
    /// - Phase 1 (Cartesian-H): left fixed, right component moves.
    /// - Phase 2 (Tensor): both components move simultaneously.
    public struct OutgoingEdges: Sequence {
        @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
        @usableFromInline let leftOutgoing1: G.OutgoingEdges?  // Cartesian-G phase
        // A caller can supply different rows for the single and simultaneous moves.
        @usableFromInline let supplied: (right: H.OutgoingEdges, tensorLeft: G.OutgoingEdges, tensorRight: H.OutgoingEdges)?
        @usableFromInline let product: StrongProductGraph<G, H>

        @inlinable
        public init(
            vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
            leftOutgoing1: G.OutgoingEdges,
            rightOutgoing1: H.OutgoingEdges,
            leftOutgoing2: G.OutgoingEdges,
            rightOutgoing2: H.OutgoingEdges,
            left: G,
            right: H
        ) {
            self.vertex = vertex
            self.leftOutgoing1 = leftOutgoing1
            self.supplied = (rightOutgoing1, leftOutgoing2, rightOutgoing2)
            self.product = .init(left: left, right: right)
        }

        @inlinable init(vertex: VertexDescriptor, product: StrongProductGraph<G, H>) {
            self.vertex = vertex
            self.product = product
            leftOutgoing1 = product.cancellation.hasRunOut ? nil : product.left.outgoingEdges(of: vertex.first)
            supplied = nil
        }

        /// Creates an iterator over outgoing edges from this product vertex.
        @inlinable public func makeIterator() -> Iterator {
            Iterator(self)
        }

        /// An iterator that yields strong product edges in three phases: Cartesian-G, Cartesian-H, then Tensor.
        public struct Iterator: IteratorProtocol {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline var leftIter1: G.OutgoingEdges.Iterator?
            @usableFromInline var rightIter1: H.OutgoingEdges.Iterator?
            @usableFromInline var leftIter2: G.OutgoingEdges.Iterator?
            // Explicit tensor rows and repeatable collections need no neighbor buffer.
            @usableFromInline let replay: Bool
            @usableFromInline var neighbors = ProductNeighbors<G.VertexDescriptor, H.VertexDescriptor>()
            @usableFromInline var currentLeftDest: G.VertexDescriptor?
            @usableFromInline var rightRow: ProductEdgeRow<H.OutgoingEdges>?
            @usableFromInline let product: StrongProductGraph<G, H>
            @usableFromInline var phase: Int  // 0 = Cartesian-G, 1 = Cartesian-H, 2 = Tensor

            @inline(__always)
            @inlinable init(_ sequence: OutgoingEdges) {
                vertex = sequence.vertex
                leftIter1 = sequence.product.cancellation.hasRunOut ? nil : sequence.leftOutgoing1?.makeIterator()
                phase = 0
                if let supplied = sequence.supplied {
                    replay = false
                    rightIter1 = sequence.product.cancellation.hasRunOut ? nil : supplied.right.makeIterator()
                    leftIter2 = sequence.product.cancellation.hasRunOut ? nil : supplied.tensorLeft.makeIterator()
                    rightRow = ProductEdgeRow(supplied.tensorRight)
                } else {
                    replay = !(G.OutgoingEdges.self is any Collection.Type && H.OutgoingEdges.self is any Collection.Type)
                    leftIter2 = replay || sequence.product.cancellation.hasRunOut ? nil : sequence.leftOutgoing1?.makeIterator()
                }
                product = sequence.product
            }

            @inlinable
            public init(
                vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                leftIter1: G.OutgoingEdges.Iterator,
                rightIter1: H.OutgoingEdges.Iterator,
                leftIter2: G.OutgoingEdges.Iterator,
                currentLeftDest: G.VertexDescriptor?,
                rightOutgoing2: H.OutgoingEdges,
                rightIter2: H.OutgoingEdges.Iterator,
                left: G,
                right: H,
                phase: Int
            ) {
                self.vertex = vertex
                self.leftIter1 = leftIter1
                self.rightIter1 = rightIter1
                self.leftIter2 = leftIter2
                self.currentLeftDest = currentLeftDest
                self.rightRow = ProductEdgeRow(rightOutgoing2, continuing: rightIter2)
                self.product = .init(left: left, right: right)
                self.phase = phase
                self.replay = false
            }

            @inlinable
            @inline(__always)
            public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                let cancellation = product.cancellation
                guard !cancellation.hasRunOut else { return nil }
                if phase == 0 {
                    while !cancellation.hasRunOut, let e = leftIter1?.next() {
                        if !cancellation.hasRunOut, let d = product.left.destination(of: e), !cancellation.hasRunOut {
                            if replay { neighbors.appendLeft(d) }
                            return SimpleEdge(source: vertex, destination: Pair(d, vertex.second))
                        }
                    }
                    if rightIter1 == nil {
                        guard !cancellation.hasRunOut else { return nil }
                        let row = product.right.outgoingEdges(of: vertex.second)
                        rightIter1 = cancellation.hasRunOut ? nil : row.makeIterator()
                        if !replay { rightRow = ProductEdgeRow(row) }
                    }
                    phase = 1
                }
                if phase == 1 {
                    while !cancellation.hasRunOut, let e = rightIter1?.next() {
                        if !cancellation.hasRunOut, let d = product.right.destination(of: e), !cancellation.hasRunOut {
                            if replay && neighbors.first != nil { neighbors.right.append(d) }
                            return SimpleEdge(source: vertex, destination: Pair(vertex.first, d))
                        }
                    }
                    phase = 2
                }
                // Phase 2: Tensor — both components move
                if replay {
                    guard !cancellation.hasRunOut, let pair = neighbors.next() else { return nil }
                    return SimpleEdge(source: vertex, destination: pair)
                }
                while rightRow?.knownEmpty == false {
                    if currentLeftDest == nil {
                        guard !cancellation.hasRunOut, let e = leftIter2?.next(), !cancellation.hasRunOut, let gd = product.left.destination(of: e),
                            !cancellation.hasRunOut
                        else {
                            return nil
                        }
                        currentLeftDest = gd
                        rightRow?.restart()
                    }
                    if let gd = currentLeftDest, !cancellation.hasRunOut, let e = rightRow?.nextInStrongProduct(),
                        !cancellation.hasRunOut, let hd = product.right.destination(of: e), !cancellation.hasRunOut
                    {
                        return SimpleEdge(source: vertex, destination: Pair(gd, hd))
                    }
                    currentLeftDest = nil
                }
                return nil
            }
        }
    }

    /// Returns all outgoing edges from the given product vertex.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
        OutgoingEdges(vertex: vertex, product: self)
    }

    /// Returns the source of a product edge.
    @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }
    /// Returns the destination of a product edge.
    @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

    /// The out-degree of a product vertex equals G.outDegree(u) + H.outDegree(v) + G.outDegree(u) × H.outDegree(v).
    @inlinable public func outDegree(of vertex: VertexDescriptor) -> Int {
        let gd = left.outDegree(of: vertex.first)
        let hd = right.outDegree(of: vertex.second)
        return gd + hd + gd * hd
    }
}

// MARK: - BidirectionalGraph

extension StrongProductGraph: BidirectionalGraph where G: BidirectionalGraph, H: BidirectionalGraph {
    /// A sequence of incoming edges to a product vertex.
    ///
    /// Emits edges in three phases: Cartesian-G (left source varies, right fixed),
    /// Cartesian-H (left fixed, right source varies), then Tensor (both sources vary).
    public struct IncomingEdges: Sequence {
        @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
        @usableFromInline let leftIncoming1: G.IncomingEdges?  // Cartesian-G phase
        // A caller can supply different rows for the single and simultaneous moves.
        @usableFromInline let supplied: (right: H.IncomingEdges, tensorLeft: G.IncomingEdges, tensorRight: H.IncomingEdges)?
        @usableFromInline let product: StrongProductGraph<G, H>

        @inlinable public init(
            vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
            leftIncoming1: G.IncomingEdges,
            rightIncoming1: H.IncomingEdges,
            leftIncoming2: G.IncomingEdges,
            rightIncoming2: H.IncomingEdges,
            left: G,
            right: H
        ) {
            self.vertex = vertex
            self.leftIncoming1 = leftIncoming1
            self.supplied = (rightIncoming1, leftIncoming2, rightIncoming2)
            self.product = .init(left: left, right: right)
        }

        @inlinable init(vertex: VertexDescriptor, product: StrongProductGraph<G, H>) {
            self.vertex = vertex
            self.product = product
            leftIncoming1 = product.cancellation.hasRunOut ? nil : product.left.incomingEdges(of: vertex.first)
            supplied = nil
        }

        /// Creates an iterator over this sequence.
        @inlinable public func makeIterator() -> Iterator {
            Iterator(self)
        }

        /// An iterator over incoming edges of a strong product vertex.
        public struct Iterator: IteratorProtocol {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline var leftIter1: G.IncomingEdges.Iterator?
            @usableFromInline var rightIter1: H.IncomingEdges.Iterator?
            @usableFromInline var leftIter2: G.IncomingEdges.Iterator?
            // Explicit tensor rows and repeatable collections need no neighbor buffer.
            @usableFromInline let replay: Bool
            @usableFromInline var neighbors = ProductNeighbors<G.VertexDescriptor, H.VertexDescriptor>()
            @usableFromInline var currentLeftSrc: G.VertexDescriptor?
            @usableFromInline var rightRow: ProductEdgeRow<H.IncomingEdges>?
            @usableFromInline let product: StrongProductGraph<G, H>
            @usableFromInline var phase: Int

            @inline(__always)
            @inlinable init(_ sequence: IncomingEdges) {
                vertex = sequence.vertex
                leftIter1 = sequence.product.cancellation.hasRunOut ? nil : sequence.leftIncoming1?.makeIterator()
                phase = 0
                if let supplied = sequence.supplied {
                    replay = false
                    rightIter1 = sequence.product.cancellation.hasRunOut ? nil : supplied.right.makeIterator()
                    leftIter2 = sequence.product.cancellation.hasRunOut ? nil : supplied.tensorLeft.makeIterator()
                    rightRow = ProductEdgeRow(supplied.tensorRight)
                } else {
                    replay = !(G.IncomingEdges.self is any Collection.Type && H.IncomingEdges.self is any Collection.Type)
                    leftIter2 = replay || sequence.product.cancellation.hasRunOut ? nil : sequence.leftIncoming1?.makeIterator()
                }
                product = sequence.product
            }

            @inlinable public init(
                vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                leftIter1: G.IncomingEdges.Iterator,
                rightIter1: H.IncomingEdges.Iterator,
                leftIter2: G.IncomingEdges.Iterator,
                currentLeftSrc: G.VertexDescriptor?,
                rightIncoming2: H.IncomingEdges,
                rightIter2: H.IncomingEdges.Iterator,
                left: G,
                right: H,
                phase: Int
            ) {
                self.vertex = vertex
                self.leftIter1 = leftIter1
                self.rightIter1 = rightIter1
                self.leftIter2 = leftIter2
                self.currentLeftSrc = currentLeftSrc
                self.rightRow = ProductEdgeRow(rightIncoming2, continuing: rightIter2)
                self.product = .init(left: left, right: right)
                self.phase = phase
                self.replay = false
            }

            @inlinable
            @inline(__always)
            public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                let cancellation = product.cancellation
                guard !cancellation.hasRunOut else { return nil }
                if phase == 0 {
                    while !cancellation.hasRunOut, let e = leftIter1?.next() {
                        if !cancellation.hasRunOut, let s = product.left.source(of: e), !cancellation.hasRunOut {
                            if replay { neighbors.appendLeft(s) }
                            return SimpleEdge(source: Pair(s, vertex.second), destination: vertex)
                        }
                    }
                    if rightIter1 == nil {
                        guard !cancellation.hasRunOut else { return nil }
                        let row = product.right.incomingEdges(of: vertex.second)
                        rightIter1 = cancellation.hasRunOut ? nil : row.makeIterator()
                        if !replay { rightRow = ProductEdgeRow(row) }
                    }
                    phase = 1
                }
                if phase == 1 {
                    while !cancellation.hasRunOut, let e = rightIter1?.next() {
                        if !cancellation.hasRunOut, let s = product.right.source(of: e), !cancellation.hasRunOut {
                            if replay && neighbors.first != nil { neighbors.right.append(s) }
                            return SimpleEdge(source: Pair(vertex.first, s), destination: vertex)
                        }
                    }
                    phase = 2
                }
                if replay {
                    guard !cancellation.hasRunOut, let pair = neighbors.next() else { return nil }
                    return SimpleEdge(source: pair, destination: vertex)
                }
                while rightRow?.knownEmpty == false {
                    if currentLeftSrc == nil {
                        guard !cancellation.hasRunOut, let e = leftIter2?.next(), !cancellation.hasRunOut, let gs = product.left.source(of: e),
                            !cancellation.hasRunOut
                        else {
                            return nil
                        }
                        currentLeftSrc = gs
                        rightRow?.restart()
                    }
                    if let gs = currentLeftSrc, !cancellation.hasRunOut, let e = rightRow?.nextInStrongProduct(),
                        !cancellation.hasRunOut, let hs = product.right.source(of: e), !cancellation.hasRunOut
                    {
                        return SimpleEdge(source: Pair(gs, hs), destination: vertex)
                    }
                    currentLeftSrc = nil
                }
                return nil
            }
        }
    }

    /// Returns all incoming edges to a product vertex.
    ///
    /// - Complexity: O(1) to create; O(G.inDegree(u) + H.inDegree(v) + G.inDegree(u) × H.inDegree(v)) to iterate.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
        IncomingEdges(vertex: vertex, product: self)
    }

    /// The in-degree equals G.inDegree(u) + H.inDegree(v) + G.inDegree(u) × H.inDegree(v).
    @inlinable public func inDegree(of vertex: VertexDescriptor) -> Int {
        let gi = left.inDegree(of: vertex.first)
        let hi = right.inDegree(of: vertex.second)
        return gi + hi + gi * hi
    }
}

// MARK: - EdgeListGraph

extension StrongProductGraph: EdgeListGraph where G: EdgeListGraph & VertexListGraph, H: EdgeListGraph & VertexListGraph {
    /// A sequence of all edges in the strong product graph.
    public struct Edges: Sequence {
        @usableFromInline let product: StrongProductGraph<G, H>
        @usableFromInline let pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>

        @inlinable init(product: StrongProductGraph<G, H>, pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>) {
            self.product = product
            self.pairs = pairs
        }

        /// Enumerates outgoing edges from the supplied vertex pairs, in order.
        @inlinable
        public init(allVertices: [Pair<G.VertexDescriptor, H.VertexDescriptor>], left: G, right: H) {
            self.init(product: .init(left: left, right: right), pairs: .explicit(allVertices))
        }

        /// Creates an independent iterator over the product edges.
        @inlinable public func makeIterator() -> Iterator {
            Iterator(cursor: ProductEdgeIterator(product: product, vertices: pairs.makeIterator()))
        }

        /// An iterator that walks each product vertex and yields its outgoing edges.
        public struct Iterator: IteratorProtocol {
            @usableFromInline typealias Cursor = ProductEdgeIterator<
                StrongProductGraph<G, H>, ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator
            >
            @usableFromInline var cursor: Cursor

            @inlinable init(cursor: Cursor) {
                self.cursor = cursor
            }

            /// Iterates outgoing edges from the supplied vertex pairs, in order.
            @inlinable
            public init(allVertices: [Pair<G.VertexDescriptor, H.VertexDescriptor>], left: G, right: H) {
                self = Edges(allVertices: allVertices, left: left, right: right).makeIterator()
            }

            @inlinable public mutating func next() -> EdgeDescriptor? { cursor.next() }
        }
    }

    /// Returns the product edges in vertex order, storing only the factor vertex lists.
    @inlinable
    public func edges() -> Edges {
        Edges(product: self, pairs: vertices().pairs)
    }

    /// Counting E as directed steps, the total number of edges equals |E(G)| × |V(H)| + |E(H)| × |V(G)| + |E(G)| × |E(H)|.
    @inlinable public var edgeCount: Int {
        let ge = left.productStepCount
        let he = right.productStepCount
        let gv = left.vertexCount
        let hv = right.vertexCount
        return ge * hv + he * gv + ge * he
    }
}

// MARK: - Sendable

extension StrongProductGraph: Sendable where G: Sendable, H: Sendable {}

// MARK: - Convenience

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns a lazy view of the strong product of this graph with another.
    ///
    /// In G ⊠ H, vertex (u,v) connects to (u',v') when either or both components move, including loops.
    /// On simple loopless graphs this equals the union of the Cartesian and tensor products.
    /// - Complexity: O(1) to create; O(G.outDegree(u) + H.outDegree(v) + G.outDegree(u) × H.outDegree(v)) per `outgoingEdges(of:)`.
    @inlinable
    public func strongProduct<H: IncidenceGraph>(with h: H) -> StrongProductGraph<Self, H>
    where H.VertexDescriptor: Hashable {
        StrongProductGraph(left: self, right: h)
    }
}
