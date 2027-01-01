#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    /// A lazy view of the lexicographic (composition) product of two graphs (G[H]).
    ///
    /// Two vertices (u₁,v₁) and (u₂,v₂) are connected by a directed edge iff:
    /// - u₁→u₂ ∈ G (regardless of v₁, v₂), OR
    /// - u₁ = u₂ AND v₁→v₂ ∈ H.
    ///
    /// Requires `H: VertexListGraph` because each G-edge fans out to every H-vertex as a destination.
    ///
    /// No edge data is stored. Edges are computed on demand.
    /// Vertex count = G.vertexCount × H.vertexCount.
    /// Count each outgoing incidence as one step, including both ends of an undirected loop.
    /// Edge count   = steps(G) × H.vertexCount² + G.vertexCount × steps(H).
    public struct LexicographicProductGraph<G: IncidenceGraph, H: IncidenceGraph & VertexListGraph>: Graph
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable {
        /// The vertex descriptor is a pair of vertex descriptors from the two factor graphs.
        public typealias VertexDescriptor = Pair<G.VertexDescriptor, H.VertexDescriptor>
        /// The edge descriptor is a simple edge between product vertices.
        public typealias EdgeDescriptor = SimpleEdge<VertexDescriptor>

        // Resolve the opt-in once, even when a search opens many rows.
        @usableFromInline let cancellation = GraphCancellation(LexicographicProductGraph.self)
        @usableFromInline let left: G
        @usableFromInline let right: H
        @usableFromInline let rightVertices: [H.VertexDescriptor]

        /// Creates a new lexicographic product graph from two factor graphs.
        ///
        /// If either factor opts into task cancellation and construction starts
        /// in a cancelled task, this view stays empty. Construct a new view to retry.
        ///
        /// - Parameters:
        ///   - left: The first factor graph (G)
        ///   - right: The second factor graph (H)
        @inlinable
        public init(left: G, right: H) {
            self.init(left: left, right: right, rightVertices: Self.factorVertices(right))
        }

        @inlinable init(left: G, right: H, rightVertices: [H.VertexDescriptor]) {
            self.left = left
            self.right = right
            self.rightVertices = rightVertices
        }
    }

    // MARK: - VertexListGraph

    extension LexicographicProductGraph: VertexListGraph where G: VertexListGraph {
        /// A sequence of all vertices in the lexicographic product graph.
        public struct Vertices: Sequence {
            @usableFromInline let pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>

            @inlinable
            init(leftVertices: [G.VertexDescriptor], rightVertices: [H.VertexDescriptor]) {
                pairs = .factors(leftVertices, rightVertices)
            }

            /// Creates an iterator over all product vertices.
            @inlinable public func makeIterator() -> Iterator { Iterator(cursor: pairs.makeIterator()) }

            /// Checks membership in O(|V₁| + |V₂|) time without enumerating pairs.
            @inlinable
            public func _customContainsEquatableElement(_ element: VertexDescriptor) -> Bool? {
                pairs.containsPair(element, cancellation: GraphCancellation(LexicographicProductGraph.self))
            }

            /// An iterator that yields every vertex pair in factor order.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let cancellation = GraphCancellation(LexicographicProductGraph.self)
                @usableFromInline var cursor: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator

                @inlinable init(cursor: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator) {
                    self.cursor = cancellation.hasRunOut ? .init(pairs: .explicit([])) : cursor
                }

                @inlinable
                init(leftVertices: [G.VertexDescriptor], rightVertices: [H.VertexDescriptor]) {
                    self.init(cursor: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.factors(leftVertices, rightVertices).makeIterator())
                }

                @inlinable public mutating func next() -> VertexDescriptor? { cursor.next(unlessCancelled: cancellation) }
            }
        }

        /// Returns a sequence of all vertices in the lexicographic product.
        @inlinable
        public func vertices() -> Vertices {
            Vertices(leftVertices: rightVertices.isEmpty ? [] : Self.factorVertices(left), rightVertices: rightVertices)
        }

        /// The total number of vertices, equal to |V(G)| × |V(H)|.
        @inlinable public var vertexCount: Int {
            guard !rightVertices.isEmpty, let leftCount = cancellation.readCount(left.vertexCount) else { return 0 }
            return leftCount * rightVertices.count
        }
    }

    // MARK: - IncidenceGraph

    extension LexicographicProductGraph: IncidenceGraph {
        /// A sequence of outgoing edges from a vertex in the lexicographic product graph.
        ///
        /// Emits edges in two phases:
        /// - Phase 1 (G-move): for each u→u' in G.outgoing(u), emit (u,v)→(u',v') for every v' ∈ H.vertices.
        /// - Phase 2 (H-move): for each v→v' in H.outgoing(v), emit (u,v)→(u,v').
        public struct OutgoingEdges: Sequence {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline let leftOutgoing: G.OutgoingEdges?
            @usableFromInline let rightOutgoing: H.OutgoingEdges?
            @usableFromInline let hAllVertices: [H.VertexDescriptor]
            @usableFromInline let left: G
            @usableFromInline let right: H
            @usableFromInline let cancellation: GraphCancellation

            @inlinable
            init(
                vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                leftOutgoing: G.OutgoingEdges,
                rightOutgoing: H.OutgoingEdges,
                hAllVertices: [H.VertexDescriptor],
                left: G,
                right: H
            ) {
                self.vertex = vertex
                self.leftOutgoing = leftOutgoing
                self.rightOutgoing = rightOutgoing
                self.hAllVertices = hAllVertices
                self.left = left
                self.right = right
                self.cancellation = GraphCancellation(LexicographicProductGraph.self)
            }

            @inline(__always) @inlinable init(vertex: VertexDescriptor, product: LexicographicProductGraph<G, H>) {
                self.vertex = vertex
                left = product.left
                right = product.right
                cancellation = product.cancellation
                hAllVertices = product.rightVertices
                leftOutgoing = hAllVertices.isEmpty ? nil : cancellation.checkedRead(product.left.outgoingEdges(of: vertex.first))
                rightOutgoing = nil
            }

            /// Creates an iterator over outgoing edges from this product vertex.
            @inline(__always) @inlinable public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator that yields lexicographic product edges in two phases: G-move fan-out, then H-move.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline var leftIter: G.OutgoingEdges.Iterator?
                @usableFromInline var currentLeftDest: G.VertexDescriptor?
                @usableFromInline var hVertexIndex: Int
                @usableFromInline var rightIter: H.OutgoingEdges.Iterator?
                @usableFromInline let hAllVertices: [H.VertexDescriptor]
                @usableFromInline let left: G
                @usableFromInline let right: H
                @usableFromInline let cancellation: GraphCancellation
                @usableFromInline var inHPhase: Bool

                @inline(__always) @inlinable init(_ sequence: OutgoingEdges) {
                    left = sequence.left
                    right = sequence.right
                    cancellation = sequence.cancellation
                    hAllVertices = sequence.hAllVertices
                    vertex = sequence.vertex
                    leftIter = sequence.cancellation.productIterator(sequence.leftOutgoing)
                    rightIter = sequence.cancellation.productIterator(sequence.rightOutgoing)
                    hVertexIndex = 0
                    // A missing iterator signals interruption. A valid empty
                    // iterator still has to advance into the right factor.
                    inHPhase = leftIter == nil
                }

                @inlinable
                init(
                    vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                    leftIter: G.OutgoingEdges.Iterator,
                    currentLeftDest: G.VertexDescriptor?,
                    hAllVertices: [H.VertexDescriptor],
                    hVertexIndex: Int,
                    rightIter: H.OutgoingEdges.Iterator,
                    left: G,
                    right: H,
                    inHPhase: Bool
                ) {
                    self.vertex = vertex
                    self.leftIter = leftIter
                    self.currentLeftDest = currentLeftDest
                    self.hVertexIndex = hVertexIndex
                    self.rightIter = rightIter
                    self.hAllVertices = hAllVertices
                    self.left = left
                    self.right = right
                    self.cancellation = GraphCancellation(LexicographicProductGraph.self)
                    self.inHPhase = inHPhase
                }

                @inline(__always) @inlinable
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    guard !cancellation.hasRunOut else {
                        inHPhase = true
                        rightIter = nil
                        return nil
                    }
                    // Phase 1: for each G-edge, fan out to all H-vertices
                    if !inHPhase {
                        while true {
                            if currentLeftDest == nil {
                                guard let next = ProductDirection.outgoing.nextNeighbor(from: &leftIter, in: left, cancellation: cancellation) else {
                                    break
                                }
                                currentLeftDest = next
                                hVertexIndex = 0
                            }
                            if let gd = currentLeftDest, hVertexIndex < hAllVertices.count {
                                let hv = hAllVertices[hVertexIndex]
                                hVertexIndex += 1
                                return SimpleEdge(source: vertex, destination: Pair(gd, hv))
                            }
                            currentLeftDest = nil
                        }
                        inHPhase = true
                        if rightIter == nil {
                            guard !cancellation.hasRunOut else { return nil }
                            let row = right.outgoingEdges(of: vertex.second)
                            rightIter = cancellation.hasRunOut ? nil : row.makeIterator()
                        }
                    }
                    // Phase 2: same G-vertex, move in H
                    guard let next = ProductDirection.outgoing.nextNeighbor(from: &rightIter, in: right, cancellation: cancellation) else {
                        return nil
                    }
                    return SimpleEdge(source: vertex, destination: Pair(vertex.first, next))
                }
            }
        }

        /// Returns all outgoing edges from the given product vertex.
        ///
        /// - Complexity: O(1) to create (uses pre-cached H-vertex array); O(G.outDegree(u) × H.vertexCount + H.outDegree(v)) to iterate.
        @inlinable @inline(__always)
        public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
            OutgoingEdges(vertex: vertex, product: self)
        }

        /// Returns the source of a product edge.
        @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }
        /// Returns the destination of a product edge.
        @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

        /// The out-degree equals G.outDegree(u) × H.vertexCount + H.outDegree(v).
        @inlinable public func outDegree(of vertex: VertexDescriptor) -> Int {
            guard !rightVertices.isEmpty else { return 0 }
            return cancellation.combinedCount(left.outDegree(of: vertex.first), right.outDegree(of: vertex.second)) { $0 * rightVertices.count + $1 }
        }
    }

    // MARK: - BidirectionalGraph

    extension LexicographicProductGraph: BidirectionalGraph where G: BidirectionalGraph, H: BidirectionalGraph {
        /// A sequence of incoming edges to a product vertex.
        ///
        /// Phase 1: for each u''→u in G, emit (u'',v'')→(u,v) for every v'' in H.vertices.
        /// Phase 2: for each v''→v in H, emit (u,v'')→(u,v).
        public struct IncomingEdges: Sequence {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline let leftIncoming: G.IncomingEdges?
            @usableFromInline let rightIncoming: H.IncomingEdges?
            @usableFromInline let hAllVertices: [H.VertexDescriptor]
            @usableFromInline let left: G
            @usableFromInline let right: H
            @usableFromInline let cancellation: GraphCancellation

            @inlinable init(
                vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                leftIncoming: G.IncomingEdges,
                rightIncoming: H.IncomingEdges,
                hAllVertices: [H.VertexDescriptor],
                left: G,
                right: H
            ) {
                self.vertex = vertex
                self.leftIncoming = leftIncoming
                self.rightIncoming = rightIncoming
                self.hAllVertices = hAllVertices
                self.left = left
                self.right = right
                self.cancellation = GraphCancellation(LexicographicProductGraph.self)
            }

            @inline(__always) @inlinable init(vertex: VertexDescriptor, product: LexicographicProductGraph<G, H>) {
                self.vertex = vertex
                left = product.left
                right = product.right
                cancellation = product.cancellation
                hAllVertices = product.rightVertices
                leftIncoming = hAllVertices.isEmpty ? nil : cancellation.checkedRead(product.left.incomingEdges(of: vertex.first))
                rightIncoming = nil
            }

            /// Creates an iterator over this sequence.
            @inline(__always) @inlinable public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator over incoming edges of a lexicographic product vertex.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline var leftIter: G.IncomingEdges.Iterator?
                @usableFromInline var currentLeftSrc: G.VertexDescriptor?
                @usableFromInline var hVertexIndex: Int
                @usableFromInline var rightIter: H.IncomingEdges.Iterator?
                @usableFromInline let hAllVertices: [H.VertexDescriptor]
                @usableFromInline let left: G
                @usableFromInline let right: H
                @usableFromInline let cancellation: GraphCancellation
                @usableFromInline var inHPhase: Bool

                @inline(__always) @inlinable init(_ sequence: IncomingEdges) {
                    left = sequence.left
                    right = sequence.right
                    cancellation = sequence.cancellation
                    hAllVertices = sequence.hAllVertices
                    vertex = sequence.vertex
                    leftIter = sequence.cancellation.productIterator(sequence.leftIncoming)
                    rightIter = sequence.cancellation.productIterator(sequence.rightIncoming)
                    hVertexIndex = 0
                    // A missing iterator signals interruption. A valid empty
                    // iterator still has to advance into the right factor.
                    inHPhase = leftIter == nil
                }

                @inlinable init(
                    vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                    leftIter: G.IncomingEdges.Iterator,
                    currentLeftSrc: G.VertexDescriptor?,
                    hAllVertices: [H.VertexDescriptor],
                    hVertexIndex: Int,
                    rightIter: H.IncomingEdges.Iterator,
                    left: G,
                    right: H,
                    inHPhase: Bool
                ) {
                    self.vertex = vertex
                    self.leftIter = leftIter
                    self.currentLeftSrc = currentLeftSrc
                    self.hVertexIndex = hVertexIndex
                    self.rightIter = rightIter
                    self.hAllVertices = hAllVertices
                    self.left = left
                    self.right = right
                    self.cancellation = GraphCancellation(LexicographicProductGraph.self)
                    self.inHPhase = inHPhase
                }

                @inline(__always) @inlinable
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    guard !cancellation.hasRunOut else {
                        inHPhase = true
                        rightIter = nil
                        return nil
                    }
                    if !inHPhase {
                        while true {
                            if currentLeftSrc == nil {
                                guard let next = ProductDirection.incoming.nextNeighbor(from: &leftIter, in: left, cancellation: cancellation) else {
                                    break
                                }
                                currentLeftSrc = next
                                hVertexIndex = 0
                            }
                            if let gs = currentLeftSrc, hVertexIndex < hAllVertices.count {
                                let hv = hAllVertices[hVertexIndex]
                                hVertexIndex += 1
                                return SimpleEdge(source: Pair(gs, hv), destination: vertex)
                            }
                            currentLeftSrc = nil
                        }
                        inHPhase = true
                        if rightIter == nil {
                            guard !cancellation.hasRunOut else { return nil }
                            let row = right.incomingEdges(of: vertex.second)
                            rightIter = cancellation.hasRunOut ? nil : row.makeIterator()
                        }
                    }
                    guard let next = ProductDirection.incoming.nextNeighbor(from: &rightIter, in: right, cancellation: cancellation) else {
                        return nil
                    }
                    return SimpleEdge(source: Pair(vertex.first, next), destination: vertex)
                }
            }
        }

        /// Returns all incoming edges to a product vertex.
        ///
        /// - Complexity: O(1) to create; O(G.inDegree(u) × H.vertexCount + H.inDegree(v)) to iterate.
        @inlinable @inline(__always)
        public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
            IncomingEdges(vertex: vertex, product: self)
        }

        /// The in-degree equals G.inDegree(u) × H.vertexCount + H.inDegree(v).
        @inlinable public func inDegree(of vertex: VertexDescriptor) -> Int {
            guard !rightVertices.isEmpty else { return 0 }
            return cancellation.combinedCount(left.inDegree(of: vertex.first), right.inDegree(of: vertex.second)) { $0 * rightVertices.count + $1 }
        }
    }

    // MARK: - EdgeLookupGraph

    extension LexicographicProductGraph: EdgeLookupGraph {
        /// Returns the first edge between the vertices in outgoing order.
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            firstEdgeInView(from: source, to: destination)
        }
    }

    // MARK: - EdgeListGraph

    extension LexicographicProductGraph: EdgeListGraph where G: EdgeListGraph & VertexListGraph, H: EdgeListGraph {
        /// A sequence of all edges in the lexicographic product graph.
        ///
        /// The sequence retains both graphs and their vertex descriptors. When
        /// all four types are Sendable, each task can create its own iterator.
        public struct Edges: Sequence {
            @usableFromInline let product: LexicographicProductGraph<G, H>
            @usableFromInline let pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>

            @inlinable init(product: LexicographicProductGraph<G, H>, pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>) {
                self.product = product
                self.pairs = pairs
            }

            /// Enumerates outgoing edges from the supplied vertex pairs, in order.
            @inlinable
            init(
                allVertices: [Pair<G.VertexDescriptor, H.VertexDescriptor>],
                hAllVertices: [H.VertexDescriptor],
                left: G,
                right: H
            ) {
                self.init(product: .init(left: left, right: right, rightVertices: hAllVertices), pairs: .explicit(allVertices))
            }

            /// Creates an independent iterator over the product edges.
            @inlinable public func makeIterator() -> Iterator {
                Iterator(cursor: ProductEdgeIterator(product: product, vertices: pairs.makeIterator()))
            }

            /// An iterator that walks each product vertex and yields its outgoing edges.
            public struct Iterator: IteratorProtocol {
                @usableFromInline typealias Cursor = ProductEdgeIterator<
                    LexicographicProductGraph<G, H>, ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator
                >
                @usableFromInline var cursor: Cursor

                @inlinable init(cursor: Cursor) {
                    self.cursor = cursor
                }

                /// Iterates outgoing edges from the supplied vertex pairs, in order.
                @inlinable
                init(
                    allVertices: [Pair<G.VertexDescriptor, H.VertexDescriptor>],
                    hAllVertices: [H.VertexDescriptor],
                    left: G,
                    right: H
                ) {
                    self = Edges(allVertices: allVertices, hAllVertices: hAllVertices, left: left, right: right).makeIterator()
                }

                @inlinable public mutating func next() -> EdgeDescriptor? { cursor.next() }
            }
        }

        /// Returns the product edges in vertex order, storing only the factor vertex lists.
        @inlinable
        public func edges() -> Edges {
            Edges(product: self, pairs: vertices().pairs)
        }

        /// Counting E as directed steps, the total number of edges equals |E(G)| × |V(H)|² + |V(G)| × |E(H)|.
        @inlinable public var edgeCount: Int {
            let hv = rightVertices.count
            guard hv > 0, let ge = cancellation.productStepCount(left),
                let gv = cancellation.readCount(left.vertexCount),
                let he = cancellation.productStepCount(right)
            else { return 0 }
            return Int(ge * UInt(hv) * UInt(hv) + UInt(gv) * he)
        }
    }

    // MARK: - Sendable

    extension LexicographicProductGraph: Sendable where G: Sendable, H: Sendable, H.VertexDescriptor: Sendable {}

    extension LexicographicProductGraph.Edges: Sendable where G: Sendable, H: Sendable, G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension LexicographicProductGraph.Vertices: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}
    extension LexicographicProductGraph.Vertices.Iterator: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension LexicographicProductGraph: TaskCancellationProduct {}

    extension LexicographicProductGraph: CustomStringConvertible where G: VertexListGraph {
        /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
        public var description: String { viewText() }
    }

    // MARK: - Convenience

    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Returns a lazy view of the lexicographic product of this graph with another.
        ///
        /// In G[H], vertex (u,v) connects to (u',v') when u→u' ∈ G (any v') or (u=u' and v→v' ∈ H).
        /// `H` must conform to `VertexListGraph` because each G-edge fans out to all H-vertices.
        /// - Complexity: O(|V(H)|) to create (materializes H vertex list once); O(G.outDegree(u) × H.vertexCount + H.outDegree(v)) per `outgoingEdges(of:)`.
        @inlinable
        public func lexicographicProduct<H: IncidenceGraph & VertexListGraph>(with h: H) -> LexicographicProductGraph<Self, H>
        where H.VertexDescriptor: Hashable {
            LexicographicProductGraph(left: self, right: h)
        }
    }
#endif
