#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES

    /// A directed complete bipartite graph K_{m,n} with m left vertices and n right vertices.
    ///
    /// Left vertices are `0..<m` and right vertices are `m..<(m+n)`. Every left vertex has a
    /// directed edge to every right vertex. Edges are computed on demand so this type requires
    /// O(1) memory regardless of vertex counts.
    public struct CompleteBipartiteGraph {
        @usableFromInline
        let m: Int
        @usableFromInline
        let n: Int

        /// Creates a directed complete bipartite graph with an edge from every left vertex to every right vertex.
        ///
        /// - Parameters:
        ///   - leftCount: The number of left vertices, `0 ..< leftCount`.
        ///   - rightCount: The number of right vertices, which follow the left ones.
        @inlinable
        public init(leftCount: Int, rightCount: Int) {
            precondition(leftCount >= 0, "CompleteBipartiteGraph requires a non-negative left count")
            precondition(rightCount >= 0, "CompleteBipartiteGraph requires a non-negative right count")
            self.m = leftCount
            self.n = rightCount
        }
    }

    // MARK: - Graph

    extension CompleteBipartiteGraph: Graph {
        public typealias VertexDescriptor = Int
        public typealias EdgeDescriptor = SimpleEdge<Int>
    }

    extension CompleteBipartiteGraph: BipartiteGraph {
        /// Returns the declared left vertices, including isolates when the right side is empty.
        @inlinable
        public func leftPartition() -> Range<Int> { 0 ..< m }

        /// Returns the declared right vertices, including isolates when the left side is empty.
        @inlinable
        public func rightPartition() -> Range<Int> { m ..< vertexCount }

        /// Identifies the declared side of a vertex in constant time.
        @inlinable
        public func partition(of vertex: Int) -> BipartitePartition? {
            guard vertex >= 0 else { return nil }
            if vertex < m { return .left }
            return vertex - m < n ? .right : nil
        }
    }

    // MARK: - VertexListGraph

    extension CompleteBipartiteGraph: VertexListGraph {
        @inlinable
        public func vertices() -> Range<Int> { 0 ..< (m + n) }

        @inlinable
        public var vertexCount: Int { m + n }
    }

    // MARK: - IncidenceGraph

    extension CompleteBipartiteGraph: IncidenceGraph {
        /// A sequence of outgoing edges from a vertex in the complete bipartite graph.
        public struct OutgoingEdges: Sequence, Sendable {
            @usableFromInline let source: Int
            @usableFromInline let m: Int
            @usableFromInline let n: Int

            @inlinable
            init(source: Int, m: Int, n: Int) {
                self.source = source
                self.m = m
                self.n = n
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(source: source, m: m, n: n) }

            /// An iterator over outgoing edges from a vertex in the complete bipartite graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline let source: Int
                @usableFromInline let m: Int
                @usableFromInline let n: Int
                @usableFromInline var rightIndex: Int = 0

                @inlinable
                init(source: Int, m: Int, n: Int) {
                    self.source = source
                    self.m = m
                    self.n = n
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Int>? {
                    // Only left vertices emit edges
                    guard source >= 0, source < m, rightIndex < n else { return nil }
                    let destination = m + rightIndex
                    rightIndex += 1
                    return SimpleEdge(source: source, destination: destination)
                }
            }
        }

        @inlinable
        public func outgoingEdges(of vertex: Int) -> OutgoingEdges {
            OutgoingEdges(source: vertex, m: m, n: n)
        }

        @inlinable
        public func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }

        @inlinable
        public func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }

        @inlinable
        public func outDegree(of vertex: Int) -> Int {
            vertex >= 0 && vertex < m ? n : 0
        }
    }

    // MARK: - BidirectionalGraph

    extension CompleteBipartiteGraph: BidirectionalGraph {
        /// A sequence of incoming edges to a vertex in the complete bipartite graph.
        public struct IncomingEdges: Sequence, Sendable {
            @usableFromInline let destination: Int
            @usableFromInline let m: Int
            @usableFromInline let n: Int

            @inlinable
            init(destination: Int, m: Int, n: Int) {
                self.destination = destination
                self.m = m
                self.n = n
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(destination: destination, m: m, n: n) }

            /// An iterator over incoming edges to a vertex in the complete bipartite graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline let destination: Int
                @usableFromInline let m: Int
                @usableFromInline let n: Int
                @usableFromInline var leftIndex: Int = 0

                @inlinable
                init(destination: Int, m: Int, n: Int) {
                    self.destination = destination
                    self.m = m
                    self.n = n
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Int>? {
                    // Only right vertices receive edges
                    guard destination >= m, destination - m < n, leftIndex < m else { return nil }
                    let src = leftIndex
                    leftIndex += 1
                    return SimpleEdge(source: src, destination: destination)
                }
            }
        }

        @inlinable
        public func incomingEdges(of vertex: Int) -> IncomingEdges {
            IncomingEdges(destination: vertex, m: m, n: n)
        }

        @inlinable
        public func inDegree(of vertex: Int) -> Int {
            vertex >= m && vertex - m < n ? m : 0
        }
    }

    // MARK: - EdgeListGraph

    extension CompleteBipartiteGraph: EdgeListGraph {
        /// A sequence of all m*n directed edges from left vertices to right vertices.
        public struct Edges: Sequence, Sendable {
            @usableFromInline let m: Int
            @usableFromInline let n: Int

            @inlinable
            init(m: Int, n: Int) {
                self.m = m
                self.n = n
            }

            /// Checks the endpoints without enumerating edges.
            @inlinable
            public func _customContainsEquatableElement(_ element: SimpleEdge<Int>) -> Bool? {
                CompleteBipartiteGraph(leftCount: m, rightCount: n).edge(from: element.source, to: element.destination) != nil
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(m: m, n: n) }

            /// An iterator over all edges in the complete bipartite graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline let m: Int
                @usableFromInline let n: Int
                @usableFromInline var left: Int = 0
                @usableFromInline var right: Int = 0

                @inlinable
                init(m: Int, n: Int) {
                    self.m = m
                    self.n = n
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Int>? {
                    guard n > 0 else { return nil }
                    guard left < m else { return nil }
                    if right >= n {
                        left += 1
                        right = 0
                    }
                    guard left < m else { return nil }
                    let edge = SimpleEdge(source: left, destination: m + right)
                    right += 1
                    return edge
                }
            }
        }

        @inlinable
        public func edges() -> Edges { Edges(m: m, n: n) }

        @inlinable
        public var edgeCount: Int { m * n }
    }

    // MARK: - AdjacencyGraph

    extension CompleteBipartiteGraph: AdjacencyGraph {
        /// A sequence of adjacent (right) vertices to a given left vertex in the complete bipartite graph.
        public struct AdjacentVertices: Sequence, Sendable {
            @usableFromInline let vertex: Int
            @usableFromInline let m: Int
            @usableFromInline let n: Int

            @inlinable
            init(vertex: Int, m: Int, n: Int) {
                self.vertex = vertex
                self.m = m
                self.n = n
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(vertex: vertex, m: m, n: n) }

            /// An iterator over adjacent vertices in the complete bipartite graph.
            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline let vertex: Int
                @usableFromInline let m: Int
                @usableFromInline let n: Int
                @usableFromInline var rightIndex: Int = 0

                @inlinable
                init(vertex: Int, m: Int, n: Int) {
                    self.vertex = vertex
                    self.m = m
                    self.n = n
                }

                @inlinable
                public mutating func next() -> Int? {
                    guard vertex >= 0, vertex < m, rightIndex < n else { return nil }
                    let result = m + rightIndex
                    rightIndex += 1
                    return result
                }
            }
        }

        @inlinable
        public func adjacentVertices(of vertex: Int) -> AdjacentVertices {
            AdjacentVertices(vertex: vertex, m: m, n: n)
        }
    }

    // MARK: - EdgeLookupGraph

    extension CompleteBipartiteGraph: EdgeLookupGraph {
        /// Returns the edge from left vertex `source` to right vertex `destination`; nil otherwise.
        @inlinable
        public func edge(from source: Int, to destination: Int) -> SimpleEdge<Int>? {
            guard source >= 0, source < m else { return nil }
            guard destination >= m, destination - m < n else { return nil }
            return SimpleEdge(source: source, destination: destination)
        }
    }

    extension CompleteBipartiteGraph: Sendable {}

    extension CompleteBipartiteGraph: TopologicallyOrderedGraph {
        /// Every left vertex precedes every right vertex, including when either partition is empty.
        public var topologicalOrder: Range<Int> { vertices() }
    }
#endif
