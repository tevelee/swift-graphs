#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES

    /// A directed ladder graph with 2n vertices arranged as two parallel paths joined by rungs.
    ///
    /// The top row is vertices `0..<n` and the bottom row is vertices `n..<2n`.
    /// - Top path edges: i → i+1 for i in 0..<(n-1)
    /// - Bottom path edges: (n+i) → (n+i+1) for i in 0..<(n-1)
    /// - Rung edges: i → n+i for i in 0..<n
    ///
    /// Total vertices: 2n, total edges: 3n-2. Edges are computed on demand so this type
    /// requires O(1) memory regardless of vertex count.
    public struct LadderGraph {
        @usableFromInline
        let n: Int

        /// Creates a directed ladder with two rails and a rung between each pair of their vertices.
        ///
        /// The top rail is `0 ..< rungCount`. Each rung leads to the vertex `rungCount` higher, on the bottom rail, so the
        /// graph has twice as many vertices as rungs.
        /// - Precondition: `rungCount` is at least 1.
        @inlinable
        public init(rungCount: Int) {
            precondition(rungCount >= 1, "LadderGraph requires at least 1 rung")
            self.n = rungCount
        }
    }

    // MARK: - Graph

    extension LadderGraph: Graph {
        public typealias VertexDescriptor = Int
        public typealias EdgeDescriptor = SimpleEdge<Int>
    }

    // MARK: - VertexListGraph

    extension LadderGraph: VertexListGraph {
        @inlinable
        public func vertices() -> Range<Int> { 0 ..< (2 * n) }

        @inlinable
        public var vertexCount: Int { 2 * n }
    }

    // MARK: - IncidenceGraph

    extension LadderGraph: IncidenceGraph {
        /// A sequence of outgoing edges from a vertex in the ladder graph.
        public struct OutgoingEdges: Sequence, Sendable {
            @usableFromInline let source: Int
            @usableFromInline let n: Int

            @inlinable
            init(source: Int, n: Int) {
                self.source = source
                self.n = n
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(source: source, n: n) }

            /// An iterator over outgoing edges from a vertex in the ladder graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline let source: Int
                @usableFromInline let n: Int
                // phase 0: path edge, phase 1: rung edge
                @usableFromInline var phase: Int = 0

                @inlinable
                init(source: Int, n: Int) {
                    self.source = source
                    self.n = n
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Int>? {
                    guard source >= 0 else { return nil }
                    if phase == 0 {
                        phase = 1
                        // Compare the offset within the rail without doubling n.
                        let offset = source < n ? source : source - n
                        if offset < n - 1 {
                            return SimpleEdge(source: source, destination: source + 1)
                        }
                    }
                    if phase == 1 {
                        phase = 2
                        // Rung: top vertex i → bottom vertex n+i
                        if source < n {
                            return SimpleEdge(source: source, destination: source + n)
                        }
                    }
                    return nil
                }
            }
        }

        @inlinable
        public func outgoingEdges(of vertex: Int) -> OutgoingEdges {
            OutgoingEdges(source: vertex, n: n)
        }

        @inlinable
        public func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }

        @inlinable
        public func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }

        @inlinable
        public func outDegree(of vertex: Int) -> Int {
            guard vertex >= 0 else { return 0 }
            guard vertex < n else {
                // Bottom rail: path edge only (if not last)
                return (vertex - n < n - 1) ? 1 : 0
            }
            // Top rail: path edge (if not last) + rung = 1 or 2
            return (vertex < n - 1) ? 2 : 1
        }
    }

    // MARK: - BidirectionalGraph

    extension LadderGraph: BidirectionalGraph {
        /// A sequence of incoming edges to a vertex in the ladder graph.
        public struct IncomingEdges: Sequence, Sendable {
            @usableFromInline let destination: Int
            @usableFromInline let n: Int

            @inlinable
            init(destination: Int, n: Int) {
                self.destination = destination
                self.n = n
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(destination: destination, n: n) }

            /// An iterator over incoming edges to a vertex in the ladder graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline let destination: Int
                @usableFromInline let n: Int
                // phase 0: rung (bottom vertices only), phase 1: path predecessor
                @usableFromInline var phase: Int = 0

                @inlinable
                init(destination: Int, n: Int) {
                    self.destination = destination
                    self.n = n
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Int>? {
                    guard destination >= 0, destination - n < n else { return nil }
                    if phase == 0 {
                        phase = 1
                        // Bottom vertices receive a rung from the corresponding top vertex
                        if destination >= n {
                            return SimpleEdge(source: destination - n, destination: destination)
                        }
                    }
                    if phase == 1 {
                        phase = 2
                        // Top path predecessor: top i receives from i-1 (if i > 0)
                        if destination > 0, destination < n {
                            return SimpleEdge(source: destination - 1, destination: destination)
                        }
                        // Bottom path predecessor: n+i receives from n+i-1 (if i > 0)
                        if destination > n {
                            return SimpleEdge(source: destination - 1, destination: destination)
                        }
                    }
                    return nil
                }
            }
        }

        @inlinable
        public func incomingEdges(of vertex: Int) -> IncomingEdges {
            IncomingEdges(destination: vertex, n: n)
        }

        @inlinable
        public func inDegree(of vertex: Int) -> Int {
            guard vertex >= 0, vertex - n < n else { return 0 }
            guard vertex < n else {
                // Bottom rail: rung always + path predecessor (first bottom has none)
                return vertex > n ? 2 : 1
            }
            // Top rail: path predecessor only (first has none)
            return vertex > 0 ? 1 : 0
        }
    }

    // MARK: - EdgeListGraph

    extension LadderGraph: EdgeListGraph {
        /// A sequence of all 3n-2 directed edges: top path, bottom path, then rungs.
        public struct Edges: Sequence, Sendable {
            @usableFromInline let n: Int

            @inlinable
            init(n: Int) { self.n = n }

            /// Checks the endpoints without enumerating edges.
            @inlinable
            public func _customContainsEquatableElement(_ element: SimpleEdge<Int>) -> Bool? {
                LadderGraph(rungCount: n).edge(from: element.source, to: element.destination) != nil
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(n: n) }

            /// An iterator over all edges in the ladder graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline let n: Int
                // Each section has its own offset so iteration never needs the total edge count.
                @usableFromInline var top: Int = 0
                @usableFromInline var bottom: Int = 0
                @usableFromInline var rung: Int = 0

                @inlinable
                init(n: Int) { self.n = n }

                @inlinable
                public mutating func next() -> SimpleEdge<Int>? {
                    if top < n - 1 {
                        defer { top += 1 }
                        return SimpleEdge(source: top, destination: top + 1)
                    }
                    if bottom < n - 1 {
                        defer { bottom += 1 }
                        return SimpleEdge(source: n + bottom, destination: n + bottom + 1)
                    }
                    if rung < n {
                        defer { rung += 1 }
                        return SimpleEdge(source: rung, destination: n + rung)
                    }
                    return nil
                }
            }
        }

        @inlinable
        public func edges() -> Edges { Edges(n: n) }

        @inlinable
        public var edgeCount: Int { 2 * (n - 1) + n }
    }

    // MARK: - AdjacencyGraph

    extension LadderGraph: AdjacencyGraph {
        /// A sequence of adjacent (successor) vertices to a given vertex in the ladder graph.
        public struct AdjacentVertices: Sequence, Sendable {
            @usableFromInline let vertex: Int
            @usableFromInline let n: Int

            @inlinable
            init(vertex: Int, n: Int) {
                self.vertex = vertex
                self.n = n
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(vertex: vertex, n: n) }

            /// An iterator over adjacent vertices in the ladder graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline var edges: OutgoingEdges.Iterator

                @inlinable
                init(vertex: Int, n: Int) {
                    edges = OutgoingEdges.Iterator(source: vertex, n: n)
                }

                @inlinable
                public mutating func next() -> Int? { edges.next()?.destination }
            }
        }

        @inlinable
        public func adjacentVertices(of vertex: Int) -> AdjacentVertices {
            AdjacentVertices(vertex: vertex, n: n)
        }
    }

    // MARK: - EdgeLookupGraph

    extension LadderGraph: EdgeLookupGraph {
        /// Returns the edge u→v if it exists in the ladder graph; nil otherwise.
        @inlinable
        public func edge(from source: Int, to destination: Int) -> SimpleEdge<Int>? {
            guard source >= 0, destination > source else { return nil }
            // Compare offsets so a lookup never needs to form 2 * n or source + n.
            let step = destination - source
            let rung = source < n && step == n
            let rail = step == 1 && (destination < n || (source >= n && destination - n < n))
            guard rung || rail else { return nil }
            return SimpleEdge(source: source, destination: destination)
        }
    }

    extension LadderGraph: Sendable {}

    extension LadderGraph: TopologicallyOrderedGraph {
        /// Edges advance along a rail or cross from the top rail to the bottom rail.
        public var topologicalOrder: Range<Int> { vertices() }
    }
#endif
