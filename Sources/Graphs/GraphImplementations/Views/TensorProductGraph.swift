#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    /// A lazy view of the tensor (categorical) product of two graphs (G × H).
    ///
    /// Two vertices (u₁,v₁) and (u₂,v₂) are connected by a directed edge iff
    /// u₁→u₂ ∈ G AND v₁→v₂ ∈ H (both components must move simultaneously).
    ///
    /// An incidence iterator requests the right row only after finding a left neighbor.
    /// It buffers a non-collection right row as it consumes it. Degree queries also
    /// skip the right factor when the left degree is zero. To reuse single-pass
    /// rows across product vertices, memoize the factors before forming the product.
    /// Vertex count = G.vertexCount × H.vertexCount.
    /// Edge count is the product of the outgoing incidence counts of both graphs.
    public struct TensorProductGraph<G: IncidenceGraph, H: IncidenceGraph>: Graph
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable {
        /// The vertex descriptor is a pair of vertex descriptors from the two factor graphs.
        public typealias VertexDescriptor = Pair<G.VertexDescriptor, H.VertexDescriptor>
        /// The edge descriptor is a simple edge between product vertices.
        public typealias EdgeDescriptor = SimpleEdge<VertexDescriptor>

        // Resolve the opt-in once, even when a search opens many rows.
        @usableFromInline let cancellation = GraphCancellation(TensorProductGraph.self)
        @usableFromInline let left: G
        @usableFromInline let right: H

        /// Creates a new tensor product graph from two factor graphs.
        ///
        /// - Parameters:
        ///   - left: The first factor graph (G)
        ///   - right: The second factor graph (H)
        @inlinable
        public init(left: G, right: H) {
            self.left = left
            self.right = right
        }
    }

    // MARK: - VertexListGraph

    extension TensorProductGraph: VertexListGraph where G: VertexListGraph, H: VertexListGraph {
        /// A sequence of all vertices in the tensor product graph.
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
                pairs.containsPair(element, cancellation: GraphCancellation(TensorProductGraph.self))
            }

            /// An iterator that yields every vertex pair in factor order.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let cancellation = GraphCancellation(TensorProductGraph.self)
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

        /// Returns a sequence of all vertices in the tensor product.
        @inlinable
        public func vertices() -> Vertices {
            let lists = vertexLists()
            return Vertices(leftVertices: lists.left, rightVertices: lists.right)
        }

        /// The total number of vertices, equal to |V(G)| × |V(H)|.
        @inlinable public var vertexCount: Int {
            cancellation.combinedCount(left.vertexCount, right.vertexCount, *)
        }
    }

    // MARK: - IncidenceGraph

    extension TensorProductGraph: IncidenceGraph {
        /// A sequence of outgoing edges from a vertex in the tensor product graph.
        ///
        /// For (u,v), emits (u,v)→(u',v') for every u→u' ∈ G and every v→v' ∈ H.
        public struct OutgoingEdges: Sequence {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline let leftOutgoing: G.OutgoingEdges?
            @usableFromInline let rightOutgoing: H.OutgoingEdges?
            @usableFromInline let product: TensorProductGraph<G, H>

            @inlinable
            init(
                vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                leftOutgoing: G.OutgoingEdges,
                rightOutgoing: H.OutgoingEdges,
                left: G,
                right: H
            ) {
                self.vertex = vertex
                self.leftOutgoing = leftOutgoing
                self.rightOutgoing = rightOutgoing
                self.product = .init(left: left, right: right)
            }

            @inline(__always) @inlinable init(vertex: VertexDescriptor, product: TensorProductGraph<G, H>) {
                self.vertex = vertex
                self.product = product
                rightOutgoing = nil
                leftOutgoing = product.cancellation.checkedRead(product.left.outgoingEdges(of: vertex.first))
            }

            /// Creates an iterator over outgoing edges from this product vertex.
            @inline(__always) @inlinable public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator that yields (u,v)→(u',v') for each pair of outgoing edges u→u' ∈ G and v→v' ∈ H.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline var tensor: TensorProductCursor<G.OutgoingEdges, H.OutgoingEdges, G.VertexDescriptor>
                @usableFromInline let product: TensorProductGraph<G, H>

                @inline(__always) @inlinable init(_ sequence: OutgoingEdges) {
                    vertex = sequence.vertex
                    tensor = .init(
                        left: sequence.product.cancellation.productIterator(sequence.leftOutgoing),
                        right: sequence.rightOutgoing.map { ProductEdgeRow($0) }
                    )
                    product = sequence.product
                }

                @inlinable
                init(
                    vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                    leftIter: G.OutgoingEdges.Iterator,
                    currentLeftDest: G.VertexDescriptor?,
                    rightOutgoing: H.OutgoingEdges,
                    rightIter: H.OutgoingEdges.Iterator,
                    left: G,
                    right: H
                ) {
                    self.vertex = vertex
                    self.tensor = .init(
                        left: leftIter,
                        right: ProductEdgeRow(rightOutgoing, continuing: rightIter),
                        current: currentLeftDest
                    )
                    self.product = .init(left: left, right: right)
                }

                @inline(__always) @inlinable
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    guard
                        let pair = tensor.next(
                            cancellation: product.cancellation,
                            leftGraph: product.left,
                            rightGraph: product.right,
                            direction: .outgoing,
                            rightVertex: vertex.second,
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

        /// The out-degree of a product vertex equals G.outDegree(u) × H.outDegree(v).
        @inlinable public func outDegree(of vertex: VertexDescriptor) -> Int {
            guard let leftDegree = cancellation.readCount(left.outDegree(of: vertex.first)), leftDegree != 0,
                let rightDegree = cancellation.readCount(right.outDegree(of: vertex.second))
            else { return 0 }
            return leftDegree * rightDegree
        }
    }

    // MARK: - BidirectionalGraph

    extension TensorProductGraph: BidirectionalGraph where G: BidirectionalGraph, H: BidirectionalGraph {
        /// A sequence of incoming edges to a vertex in the tensor product graph.
        ///
        /// For (u,v), emits (u'',v'')→(u,v) for every u''→u ∈ G and every v''→v ∈ H.
        public struct IncomingEdges: Sequence {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline let leftIncoming: G.IncomingEdges?
            @usableFromInline let rightIncoming: H.IncomingEdges?
            @usableFromInline let product: TensorProductGraph<G, H>

            @inlinable
            init(
                vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                leftIncoming: G.IncomingEdges,
                rightIncoming: H.IncomingEdges,
                left: G,
                right: H
            ) {
                self.vertex = vertex
                self.leftIncoming = leftIncoming
                self.rightIncoming = rightIncoming
                self.product = .init(left: left, right: right)
            }

            @inline(__always) @inlinable init(vertex: VertexDescriptor, product: TensorProductGraph<G, H>) {
                self.vertex = vertex
                self.product = product
                rightIncoming = nil
                leftIncoming = product.cancellation.checkedRead(product.left.incomingEdges(of: vertex.first))
            }

            /// Creates an iterator over incoming edges to this product vertex.
            @inline(__always) @inlinable public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator that yields (u'',v'')→(u,v) for each pair of incoming edges u''→u ∈ G and v''→v ∈ H.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline var tensor: TensorProductCursor<G.IncomingEdges, H.IncomingEdges, G.VertexDescriptor>
                @usableFromInline let product: TensorProductGraph<G, H>

                @inline(__always) @inlinable init(_ sequence: IncomingEdges) {
                    vertex = sequence.vertex
                    tensor = .init(
                        left: sequence.product.cancellation.productIterator(sequence.leftIncoming),
                        right: sequence.rightIncoming.map { ProductEdgeRow($0) }
                    )
                    product = sequence.product
                }

                @inlinable
                init(
                    vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                    leftIter: G.IncomingEdges.Iterator,
                    currentLeftSrc: G.VertexDescriptor?,
                    rightIncoming: H.IncomingEdges,
                    rightIter: H.IncomingEdges.Iterator,
                    left: G,
                    right: H
                ) {
                    self.vertex = vertex
                    self.tensor = .init(
                        left: leftIter,
                        right: ProductEdgeRow(rightIncoming, continuing: rightIter),
                        current: currentLeftSrc
                    )
                    self.product = .init(left: left, right: right)
                }

                @inline(__always) @inlinable
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    guard
                        let pair = tensor.next(
                            cancellation: product.cancellation,
                            leftGraph: product.left,
                            rightGraph: product.right,
                            direction: .incoming,
                            rightVertex: vertex.second,
                            rightRow: { $0.incomingEdges(of: $1) }
                        )
                    else { return nil }
                    return SimpleEdge(source: pair, destination: vertex)
                }
            }
        }

        /// Returns all incoming edges to the given product vertex.
        @inlinable @inline(__always)
        public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
            IncomingEdges(vertex: vertex, product: self)
        }

        /// The in-degree of a product vertex equals G.inDegree(u) × H.inDegree(v).
        @inlinable public func inDegree(of vertex: VertexDescriptor) -> Int {
            guard let leftDegree = cancellation.readCount(left.inDegree(of: vertex.first)), leftDegree != 0,
                let rightDegree = cancellation.readCount(right.inDegree(of: vertex.second))
            else { return 0 }
            return leftDegree * rightDegree
        }
    }

    // MARK: - EdgeLookupGraph

    extension TensorProductGraph: EdgeLookupGraph {
        /// Returns the first edge between the vertices in outgoing order.
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            firstEdgeInView(from: source, to: destination)
        }
    }

    // MARK: - EdgeListGraph

    extension TensorProductGraph: EdgeListGraph where G: EdgeListGraph & VertexListGraph, H: EdgeListGraph & VertexListGraph {
        /// A sequence of all edges in the tensor product graph.
        ///
        /// The sequence retains both graphs and their vertex descriptors. When
        /// all four types are Sendable, each task can create its own iterator.
        public struct Edges: Sequence {
            @usableFromInline let product: TensorProductGraph<G, H>
            @usableFromInline let pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>

            @inlinable init(product: TensorProductGraph<G, H>, pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>) {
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
                    TensorProductGraph<G, H>, ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator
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

        /// Counting E as directed steps, the total number of edges equals |E(G)| × |E(H)|.
        @inlinable public var edgeCount: Int {
            guard let ge = cancellation.productStepCount(left),
                let he = cancellation.productStepCount(right)
            else { return 0 }
            return ge * he
        }
    }

    // MARK: - Sendable

    extension TensorProductGraph: Sendable where G: Sendable, H: Sendable {}

    extension TensorProductGraph.Edges: Sendable where G: Sendable, H: Sendable, G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension TensorProductGraph.Vertices: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}
    extension TensorProductGraph.Vertices.Iterator: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension TensorProductGraph: TaskCancellationProduct {}

    extension TensorProductGraph: CustomStringConvertible where G: VertexListGraph, H: VertexListGraph {
        /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
        public var description: String { viewText() }
    }

    // MARK: - Convenience

    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Returns a lazy view of the tensor (categorical) product of this graph with another.
        ///
        /// In G × H, vertex (u,v) connects to (u',v') only when both u→u' ∈ G and v→v' ∈ H.
        /// - Complexity: O(1) to create; O(G.outDegree(u) × H.outDegree(v)) per `outgoingEdges(of:)`.
        @inlinable
        public func tensorProduct<H: IncidenceGraph>(with h: H) -> TensorProductGraph<Self, H>
        where H.VertexDescriptor: Hashable {
            TensorProductGraph(left: self, right: h)
        }
    }
#endif
