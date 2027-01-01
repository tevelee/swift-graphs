#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    /// A lazy view of the Cartesian product of two graphs (G □ H).
    ///
    /// Two vertices (u₁,v₁) and (u₂,v₂) are connected by a directed edge iff either:
    /// - u₁ = u₂ and v₁→v₂ ∈ H  (move in H, stay in G), or
    /// - v₁ = v₂ and u₁→u₂ ∈ G  (move in G, stay in H).
    ///
    /// No edge data is stored. Edges are computed on demand in O(outDegree) time.
    /// Vertex count = G.vertexCount × H.vertexCount.
    /// Count each outgoing incidence as one step, including both ends of an undirected loop.
    /// Edge count   = steps(G) × H.vertexCount + steps(H) × G.vertexCount.
    public struct CartesianProductGraph<G: IncidenceGraph, H: IncidenceGraph>: Graph
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable {
        /// The vertex descriptor is a pair of vertex descriptors from the two factor graphs.
        public typealias VertexDescriptor = Pair<G.VertexDescriptor, H.VertexDescriptor>
        /// The edge descriptor is a simple edge between product vertices.
        public typealias EdgeDescriptor = SimpleEdge<VertexDescriptor>

        // Resolve the opt-in once, even when a search opens many rows.
        @usableFromInline let cancellation = GraphCancellation(CartesianProductGraph.self)
        @usableFromInline let left: G
        @usableFromInline let right: H

        /// Creates a new Cartesian product graph from two factor graphs.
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

    extension CartesianProductGraph: VertexListGraph where G: VertexListGraph, H: VertexListGraph {
        /// A sequence of all vertices in the Cartesian product graph.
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
                pairs.containsPair(element, cancellation: GraphCancellation(CartesianProductGraph.self))
            }

            /// An iterator that yields every vertex pair in factor order.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let cancellation = GraphCancellation(CartesianProductGraph.self)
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

        /// Returns a sequence of all vertices in the Cartesian product.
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

    extension CartesianProductGraph: IncidenceGraph {
        /// A sequence of outgoing edges from a vertex in the Cartesian product graph.
        public struct OutgoingEdges: Sequence {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline let leftOutgoing: G.OutgoingEdges?
            @usableFromInline let rightOutgoing: H.OutgoingEdges?
            @usableFromInline let product: CartesianProductGraph<G, H>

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

            @inlinable init(vertex: VertexDescriptor, product: CartesianProductGraph<G, H>) {
                self.vertex = vertex
                self.product = product
                leftOutgoing = product.cancellation.checkedRead(product.left.outgoingEdges(of: vertex.first))
                rightOutgoing = nil
            }

            /// Creates an iterator over outgoing edges from this vertex.
            @inlinable public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator that first yields G-moves (keep v, advance u), then H-moves (keep u, advance v).
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline var leftIter: G.OutgoingEdges.Iterator?
                @usableFromInline var rightIter: H.OutgoingEdges.Iterator?
                @usableFromInline let product: CartesianProductGraph<G, H>

                @inlinable init(_ sequence: OutgoingEdges) {
                    product = sequence.product
                    vertex = sequence.vertex
                    leftIter = product.cancellation.productIterator(sequence.leftOutgoing)
                    rightIter = product.cancellation.productIterator(sequence.rightOutgoing)
                }

                @inlinable
                init(
                    vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                    leftIter: G.OutgoingEdges.Iterator,
                    rightIter: H.OutgoingEdges.Iterator,
                    left: G,
                    right: H
                ) {
                    self.vertex = vertex
                    self.leftIter = leftIter
                    self.rightIter = rightIter
                    self.product = .init(left: left, right: right)
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    if leftIter != nil {
                        if let next = ProductDirection.outgoing.nextNeighbor(from: &leftIter, in: product.left, cancellation: product.cancellation) {
                            return SimpleEdge(source: vertex, destination: Pair(next, vertex.second))
                        }
                        if rightIter == nil {
                            guard !product.cancellation.hasRunOut else { return nil }
                            let row = product.right.outgoingEdges(of: vertex.second)
                            rightIter = product.cancellation.hasRunOut ? nil : row.makeIterator()
                        }
                    }
                    guard let next = ProductDirection.outgoing.nextNeighbor(from: &rightIter, in: product.right, cancellation: product.cancellation) else {
                        return nil
                    }
                    return SimpleEdge(source: vertex, destination: Pair(vertex.first, next))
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
        /// Returns the out-degree of a product vertex (sum of out-degrees in both factor graphs).
        @inlinable public func outDegree(of vertex: VertexDescriptor) -> Int {
            cancellation.combinedCount(left.outDegree(of: vertex.first), right.outDegree(of: vertex.second), +)
        }
    }

    // MARK: - BidirectionalGraph

    extension CartesianProductGraph: BidirectionalGraph where G: BidirectionalGraph, H: BidirectionalGraph {
        /// A sequence of incoming edges to a vertex in the Cartesian product graph.
        public struct IncomingEdges: Sequence {
            @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
            @usableFromInline let leftIncoming: G.IncomingEdges?
            @usableFromInline let rightIncoming: H.IncomingEdges?
            @usableFromInline let product: CartesianProductGraph<G, H>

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

            @inlinable init(vertex: VertexDescriptor, product: CartesianProductGraph<G, H>) {
                self.vertex = vertex
                self.product = product
                leftIncoming = product.cancellation.checkedRead(product.left.incomingEdges(of: vertex.first))
                rightIncoming = nil
            }

            /// Creates an iterator over incoming edges to this vertex.
            @inlinable public func makeIterator() -> Iterator {
                Iterator(self)
            }

            /// An iterator that first yields G-incoming edges, then H-incoming edges.
            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>
                @usableFromInline var leftIter: G.IncomingEdges.Iterator?
                @usableFromInline var rightIter: H.IncomingEdges.Iterator?
                @usableFromInline let product: CartesianProductGraph<G, H>

                @inlinable init(_ sequence: IncomingEdges) {
                    product = sequence.product
                    vertex = sequence.vertex
                    leftIter = product.cancellation.productIterator(sequence.leftIncoming)
                    rightIter = product.cancellation.productIterator(sequence.rightIncoming)
                }

                @inlinable
                init(
                    vertex: Pair<G.VertexDescriptor, H.VertexDescriptor>,
                    leftIter: G.IncomingEdges.Iterator,
                    rightIter: H.IncomingEdges.Iterator,
                    left: G,
                    right: H
                ) {
                    self.vertex = vertex
                    self.leftIter = leftIter
                    self.rightIter = rightIter
                    self.product = .init(left: left, right: right)
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Pair<G.VertexDescriptor, H.VertexDescriptor>>? {
                    if leftIter != nil {
                        if let next = ProductDirection.incoming.nextNeighbor(from: &leftIter, in: product.left, cancellation: product.cancellation) {
                            return SimpleEdge(source: Pair(next, vertex.second), destination: vertex)
                        }
                        if rightIter == nil {
                            guard !product.cancellation.hasRunOut else { return nil }
                            let row = product.right.incomingEdges(of: vertex.second)
                            rightIter = product.cancellation.hasRunOut ? nil : row.makeIterator()
                        }
                    }
                    guard let next = ProductDirection.incoming.nextNeighbor(from: &rightIter, in: product.right, cancellation: product.cancellation) else {
                        return nil
                    }
                    return SimpleEdge(source: Pair(vertex.first, next), destination: vertex)
                }
            }
        }

        /// Returns all incoming edges to the given product vertex.
        @inlinable
        public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
            IncomingEdges(vertex: vertex, product: self)
        }

        /// Returns the in-degree of a product vertex (sum of in-degrees in both factor graphs).
        @inlinable public func inDegree(of vertex: VertexDescriptor) -> Int {
            cancellation.combinedCount(left.inDegree(of: vertex.first), right.inDegree(of: vertex.second), +)
        }
    }

    // MARK: - EdgeLookupGraph

    extension CartesianProductGraph: EdgeLookupGraph {
        /// Returns the first edge between the vertices in outgoing order.
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            firstEdgeInView(from: source, to: destination)
        }
    }

    // MARK: - EdgeListGraph

    extension CartesianProductGraph: EdgeListGraph where G: EdgeListGraph & VertexListGraph, H: EdgeListGraph & VertexListGraph {
        /// A sequence of all edges in the Cartesian product graph.
        ///
        /// The sequence retains both graphs and their vertex descriptors. When
        /// all four types are Sendable, each task can create its own iterator.
        public struct Edges: Sequence {
            @usableFromInline let product: CartesianProductGraph<G, H>
            @usableFromInline let pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>

            @inlinable init(product: CartesianProductGraph<G, H>, pairs: ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>) {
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
                    CartesianProductGraph<G, H>, ProductVertexPairs<G.VertexDescriptor, H.VertexDescriptor>.Iterator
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

        /// Counting E as directed steps, the total number of edges: |E(G)| × |V(H)| + |E(H)| × |V(G)|.
        @inlinable public var edgeCount: Int {
            guard let ge = cancellation.productStepCount(left),
                let hv = cancellation.readCount(right.vertexCount),
                let he = cancellation.productStepCount(right),
                let gv = cancellation.readCount(left.vertexCount)
            else { return 0 }
            return Int(ge * UInt(hv) + he * UInt(gv))
        }
    }

    // MARK: - Sendable

    extension CartesianProductGraph: Sendable where G: Sendable, H: Sendable {}

    extension CartesianProductGraph.Edges: Sendable where G: Sendable, H: Sendable, G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension CartesianProductGraph.Vertices: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}
    extension CartesianProductGraph.Vertices.Iterator: Sendable where G.VertexDescriptor: Sendable, H.VertexDescriptor: Sendable {}

    extension CartesianProductGraph: TaskCancellationProduct {}

    extension CartesianProductGraph: CustomStringConvertible where G: VertexListGraph, H: VertexListGraph {
        /// One line per pair of vertices, such as `(A, 1) → (B, 1)`.
        public var description: String { viewText() }
    }

    // MARK: - Convenience

    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Returns a lazy view of the Cartesian product of this graph with another.
        ///
        /// In G □ H, vertex (u,v) connects to (u',v) when u→u' ∈ G, and to (u,v') when v→v' ∈ H.
        /// - Complexity: O(1) to create; O(outDegree) per `outgoingEdges(of:)` call.
        @inlinable
        public func cartesianProduct<H: IncidenceGraph>(with h: H) -> CartesianProductGraph<Self, H>
        where H.VertexDescriptor: Hashable {
            CartesianProductGraph(left: self, right: h)
        }
    }
#endif
