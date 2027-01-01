#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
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
    /// Count each outgoing incidence as one step, including both ends of an undirected loop.
    /// Edge count   = steps(G) × H.vertexCount + steps(H) × G.vertexCount + steps(G) × steps(H).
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
            init(leftVertices: [G.VertexDescriptor], rightVertices: [H.VertexDescriptor]) {
                pairs = .factors(leftVertices, rightVertices)
            }

            /// Creates an iterator over all product vertices.
            @inlinable public func makeIterator() -> Iterator { Iterator(cursor: pairs.makeIterator()) }

            /// Checks membership in O(|V₁| + |V₂|) time without enumerating pairs.
            @inlinable
            public func _customContainsEquatableElement(_ element: VertexDescriptor) -> Bool? {
                pairs.containsPair(element, cancellation: GraphCancellation(StrongProductGraph.self))
            }

            /// An iterator that yields every vertex pair in factor order.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let cancellation = GraphCancellation(StrongProductGraph.self)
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

        /// Returns a sequence of all vertices in the strong product.
        @inlinable
        public func vertices() -> Vertices {
            Vertices(leftVertices: Self.factorVertices(left), rightVertices: Self.factorVertices(right))
        }

        /// The total number of vertices, equal to |V(G)| × |V(H)|.
        @inlinable public var vertexCount: Int {
            cancellation.combinedCount(left.vertexCount, right.vertexCount, *)
        }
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
            init(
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

            @inlinable @inline(__always) init(vertex: VertexDescriptor, product: StrongProductGraph<G, H>) {
                self.vertex = vertex
                self.product = product
                leftOutgoing1 = product.cancellation.checkedRead(product.left.outgoingEdges(of: vertex.first))
                supplied = nil
            }

            /// Creates an iterator over outgoing edges from this product vertex.
            @inlinable @inline(__always) public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator that yields strong product edges in three phases: Cartesian-G, Cartesian-H, then Tensor.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline let product: StrongProductGraph<G, H>
                @usableFromInline var cursor: StrongProductCursor<G.OutgoingEdges, H.OutgoingEdges, G.VertexDescriptor, H.VertexDescriptor>

                @inline(__always)
                @inlinable init(_ sequence: OutgoingEdges) {
                    vertex = sequence.vertex
                    product = sequence.product
                    cursor = .init(leftRow: sequence.leftOutgoing1, supplied: sequence.supplied, cancellation: product.cancellation)
                }

                @inlinable
                init(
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
                    self.product = .init(left: left, right: right)
                    self.cursor = .init(
                        left: leftIter1,
                        right: rightIter1,
                        tensor: .init(
                            left: leftIter2,
                            right: ProductEdgeRow(rightOutgoing2, continuing: rightIter2),
                            current: currentLeftDest
                        ),
                        phase: phase
                    )
                }

                @inlinable
                @inline(__always)
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    guard
                        let pair = cursor.next(
                            at: vertex,
                            cancellation: product.cancellation,
                            leftGraph: product.left,
                            rightGraph: product.right,
                            direction: .outgoing,
                            rightRow: { $0.outgoingEdges(of: $1) }
                        )
                    else { return nil }
                    return SimpleEdge(source: vertex, destination: pair)
                }
            }
        }

        /// Returns all outgoing edges from the given product vertex.
        @inlinable @inline(__always)
        public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
            OutgoingEdges(vertex: vertex, product: self)
        }

        /// Returns the source of a product edge.
        @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }
        /// Returns the destination of a product edge.
        @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

        /// The out-degree of a product vertex equals G.outDegree(u) + H.outDegree(v) + G.outDegree(u) × H.outDegree(v).
        @inlinable public func outDegree(of vertex: VertexDescriptor) -> Int {
            cancellation.combinedCount(left.outDegree(of: vertex.first), right.outDegree(of: vertex.second)) { $0 + $1 + $0 * $1 }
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

            @inlinable init(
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

            @inlinable @inline(__always) init(vertex: VertexDescriptor, product: StrongProductGraph<G, H>) {
                self.vertex = vertex
                self.product = product
                leftIncoming1 = product.cancellation.checkedRead(product.left.incomingEdges(of: vertex.first))
                supplied = nil
            }

            /// Creates an iterator over this sequence.
            @inlinable @inline(__always) public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator over incoming edges of a strong product vertex.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline let product: StrongProductGraph<G, H>
                @usableFromInline var cursor: StrongProductCursor<G.IncomingEdges, H.IncomingEdges, G.VertexDescriptor, H.VertexDescriptor>

                @inline(__always)
                @inlinable init(_ sequence: IncomingEdges) {
                    vertex = sequence.vertex
                    product = sequence.product
                    cursor = .init(leftRow: sequence.leftIncoming1, supplied: sequence.supplied, cancellation: product.cancellation)
                }

                @inlinable init(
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
                    self.product = .init(left: left, right: right)
                    self.cursor = .init(
                        left: leftIter1,
                        right: rightIter1,
                        tensor: .init(
                            left: leftIter2,
                            right: ProductEdgeRow(rightIncoming2, continuing: rightIter2),
                            current: currentLeftSrc
                        ),
                        phase: phase
                    )
                }

                @inlinable
                @inline(__always)
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    guard
                        let pair = cursor.next(
                            at: vertex,
                            cancellation: product.cancellation,
                            leftGraph: product.left,
                            rightGraph: product.right,
                            direction: .incoming,
                            rightRow: { $0.incomingEdges(of: $1) }
                        )
                    else { return nil }
                    return SimpleEdge(source: pair, destination: vertex)
                }
            }
        }

        /// Returns all incoming edges to a product vertex.
        ///
        /// - Complexity: O(1) to create; O(G.inDegree(u) + H.inDegree(v) + G.inDegree(u) × H.inDegree(v)) to iterate.
        @inlinable @inline(__always)
        public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
            IncomingEdges(vertex: vertex, product: self)
        }

        /// The in-degree equals G.inDegree(u) + H.inDegree(v) + G.inDegree(u) × H.inDegree(v).
        @inlinable public func inDegree(of vertex: VertexDescriptor) -> Int {
            cancellation.combinedCount(left.inDegree(of: vertex.first), right.inDegree(of: vertex.second)) { $0 + $1 + $0 * $1 }
        }
    }

    // MARK: - EdgeLookupGraph

    extension StrongProductGraph: EdgeLookupGraph {
        /// Returns the first edge between the vertices in outgoing order.
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            firstEdgeInView(from: source, to: destination)
        }
    }

    // MARK: - EdgeListGraph

    extension StrongProductGraph: EdgeListGraph where G: EdgeListGraph & VertexListGraph, H: EdgeListGraph & VertexListGraph {
        /// A sequence of all edges in the strong product graph.
        ///
        /// The sequence retains both graphs and their vertex descriptors. When
        /// all four types are Sendable, each task can create its own iterator.
        public struct Edges: Sequence {
            @usableFromInline let product: StrongProductGraph<G, H>
            @usableFromInline let pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>

            @inlinable init(product: StrongProductGraph<G, H>, pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>) {
                self.product = product
                self.pairs = pairs
            }

            /// Enumerates outgoing edges from the supplied vertex pairs, in order.
            @inlinable
            init(allVertices: [Pair<G.VertexDescriptor, H.VertexDescriptor>], left: G, right: H) {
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
                init(allVertices: [Pair<G.VertexDescriptor, H.VertexDescriptor>], left: G, right: H) {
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
            guard let ge = cancellation.productStepCount(left),
                let he = cancellation.productStepCount(right),
                let gv = cancellation.readCount(left.vertexCount),
                let hv = cancellation.readCount(right.vertexCount)
            else { return 0 }
            return Int(ge * UInt(hv) + he * UInt(gv) + ge * he)
        }
    }

    // MARK: - Sendable

    extension StrongProductGraph: Sendable where G: Sendable, H: Sendable {}

    extension StrongProductGraph.Edges: Sendable where G: Sendable, H: Sendable, G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension StrongProductGraph.Vertices: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}
    extension StrongProductGraph.Vertices.Iterator: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension StrongProductGraph: TaskCancellationProduct {}

    extension StrongProductGraph: CustomStringConvertible where G: VertexListGraph, H: VertexListGraph {
        /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
        public var description: String { viewText() }
    }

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
#endif
