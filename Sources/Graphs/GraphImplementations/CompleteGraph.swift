#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES

    import OrderedCollections

    /// A complete graph Kₙ or a complete bipartite graph Kₘ,ₙ with edges computed on demand.
    ///
    /// The single-set initializers connect every ordered pair of distinct vertices.
    /// The two-count initializer connects each left vertex to each right vertex once.
    /// Both forms use O(V) space.
    ///
    /// An undirected view preserves both stored edges between each pair. With comparable
    /// vertices, use `graph.filterEdges { $0.source < $0.destination }.undirected()` for a simple graph.
    public struct CompleteGraph<Vertex: Hashable> {
        @usableFromInline
        let verticesStore: [Vertex]
        @usableFromInline
        let sources: OrderedSet<Vertex>
        @usableFromInline
        let destinations: OrderedSet<Vertex>

        /// The number of directed edges, excluding self-loops.
        public let edgeCount: Int

        /// Creates a complete graph over the given vertices. Duplicate values are silently ignored,
        /// preserving first-seen order.
        @inlinable
        public init(vertices: some Sequence<Vertex>) {
            let unique = UniqueElements(vertices).orderedSet
            self.verticesStore = unique.elements
            self.sources = unique
            self.destinations = unique
            self.edgeCount = unique.count * (unique.count - 1)
        }
    }

    extension CompleteGraph where Vertex == Int {
        /// Creates a complete bipartite graph with an edge from each of the first `leftCount` vertices to each of the next `rightCount`.
        ///
        /// Use `CompleteGraph(leftCount: 3, rightCount: 3).undirected()` to traverse the nine edges of K₃,₃
        /// in either direction. For explicit partition access and O(1) storage, use
        /// ``CompleteBipartiteGraph`` directly.
        @inlinable
        public init(leftCount: Int, rightCount: Int) {
            let graph = CompleteBipartiteGraph(leftCount: leftCount, rightCount: rightCount)
            self.verticesStore = Array(graph.vertices())
            self.sources = UniqueElements(graph.leftPartition()).orderedSet
            self.destinations = UniqueElements(graph.rightPartition()).orderedSet
            self.edgeCount = graph.edgeCount
        }

        /// Creates a complete graph with the vertices `0 ..< vertexCount`.
        @inlinable
        public init(vertexCount: Int) {
            self.init(vertices: 0 ..< vertexCount)
        }
    }

    // MARK: - Graph

    extension CompleteGraph: Graph {
        public typealias VertexDescriptor = Vertex
        public typealias EdgeDescriptor = SimpleEdge<Vertex>
    }

    // MARK: - VertexListGraph

    extension CompleteGraph: VertexListGraph {
        @inlinable
        public func vertices() -> [Vertex] { verticesStore }

        @inlinable
        public var vertexCount: Int { verticesStore.count }

        /// Returns whether the graph has the vertex.
        /// - Complexity: O(1) on average.
        @inlinable
        public func contains(vertex: Vertex) -> Bool { sources.contains(vertex) || destinations.contains(vertex) }
    }

    // MARK: - IncidenceGraph

    extension CompleteGraph: IncidenceGraph {
        /// A sequence of all outgoing edges from a single source vertex.
        public struct OutgoingEdges: Sequence {
            @usableFromInline let source: Vertex
            @usableFromInline let vertices: [Vertex]

            @inlinable
            init(source: Vertex, vertices: [Vertex]) {
                self.source = source
                self.vertices = vertices
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(source: source, vertices: vertices) }

            public struct Iterator: IteratorProtocol {
                @usableFromInline let source: Vertex
                @usableFromInline let vertices: [Vertex]
                @usableFromInline var index: Int = 0

                @inlinable
                init(source: Vertex, vertices: [Vertex]) {
                    self.source = source
                    self.vertices = vertices
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Vertex>? {
                    while index < vertices.count {
                        let destination = vertices[index]
                        index += 1
                        if destination != source {
                            return SimpleEdge(source: source, destination: destination)
                        }
                    }
                    return nil
                }
            }
        }

        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> OutgoingEdges {
            OutgoingEdges(source: vertex, vertices: sources.contains(vertex) ? destinations.elements : [])
        }

        @inlinable
        public func source(of edge: SimpleEdge<Vertex>) -> Vertex? { edge.source }

        @inlinable
        public func destination(of edge: SimpleEdge<Vertex>) -> Vertex? { edge.destination }

        @inlinable
        public func outDegree(of vertex: Vertex) -> Int {
            sources.contains(vertex) ? destinations.count - (destinations.contains(vertex) ? 1 : 0) : 0
        }
    }

    // MARK: - BidirectionalGraph

    extension CompleteGraph: BidirectionalGraph {
        /// A sequence of all incoming edges to a single destination vertex.
        public struct IncomingEdges: Sequence {
            @usableFromInline let destination: Vertex
            @usableFromInline let vertices: [Vertex]

            @inlinable
            init(destination: Vertex, vertices: [Vertex]) {
                self.destination = destination
                self.vertices = vertices
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(destination: destination, vertices: vertices) }

            public struct Iterator: IteratorProtocol {
                @usableFromInline let destination: Vertex
                @usableFromInline let vertices: [Vertex]
                @usableFromInline var index: Int = 0

                @inlinable
                init(destination: Vertex, vertices: [Vertex]) {
                    self.destination = destination
                    self.vertices = vertices
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Vertex>? {
                    while index < vertices.count {
                        let src = vertices[index]
                        index += 1
                        if src != destination {
                            return SimpleEdge(source: src, destination: destination)
                        }
                    }
                    return nil
                }
            }
        }

        @inlinable
        public func incomingEdges(of vertex: Vertex) -> IncomingEdges {
            IncomingEdges(destination: vertex, vertices: destinations.contains(vertex) ? sources.elements : [])
        }

        @inlinable
        public func inDegree(of vertex: Vertex) -> Int {
            destinations.contains(vertex) ? sources.count - (sources.contains(vertex) ? 1 : 0) : 0
        }
    }

    // MARK: - EdgeListGraph

    extension CompleteGraph: EdgeListGraph {
        /// A sequence of all directed edges in row-major order.
        public struct Edges: Sequence {
            @usableFromInline let graph: CompleteGraph

            @inlinable
            init(graph: CompleteGraph) { self.graph = graph }

            /// Checks the endpoints without enumerating edges.
            @inlinable
            public func _customContainsEquatableElement(_ element: SimpleEdge<Vertex>) -> Bool? {
                graph.edge(from: element.source, to: element.destination) != nil
            }

            @inlinable
            public func makeIterator() -> Iterator {
                Iterator(sources: graph.sources.elements, destinations: graph.destinations.elements)
            }

            public struct Iterator: IteratorProtocol {
                @usableFromInline let sources: [Vertex]
                @usableFromInline let destinations: [Vertex]
                @usableFromInline var sourceIndex: Int = 0
                @usableFromInline var destIndex: Int = 0

                @inlinable
                init(vertices: [Vertex]) { self.init(sources: vertices, destinations: vertices) }

                @inlinable
                init(sources: [Vertex], destinations: [Vertex]) {
                    self.sources = sources
                    self.destinations = destinations
                }

                @inlinable
                public mutating func next() -> SimpleEdge<Vertex>? {
                    guard !destinations.isEmpty else { return nil }
                    while sourceIndex < sources.count {
                        if destIndex < destinations.count {
                            let src = sources[sourceIndex]
                            let dst = destinations[destIndex]
                            destIndex += 1
                            if src != dst {
                                return SimpleEdge(source: src, destination: dst)
                            }
                        } else {
                            sourceIndex += 1
                            destIndex = 0
                        }
                    }
                    return nil
                }
            }
        }

        @inlinable
        public func edges() -> Edges { Edges(graph: self) }
    }

    // MARK: - AdjacencyGraph

    extension CompleteGraph: AdjacencyGraph {
        /// A sequence of all vertices adjacent to a given vertex.
        public struct AdjacentVertices: Sequence {
            @usableFromInline let vertex: Vertex
            @usableFromInline let vertices: [Vertex]

            @inlinable
            init(vertex: Vertex, vertices: [Vertex]) {
                self.vertex = vertex
                self.vertices = vertices
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(vertex: vertex, vertices: vertices) }

            public struct Iterator: IteratorProtocol {
                @usableFromInline let vertex: Vertex
                @usableFromInline let vertices: [Vertex]
                @usableFromInline var index: Int = 0

                @inlinable
                init(vertex: Vertex, vertices: [Vertex]) {
                    self.vertex = vertex
                    self.vertices = vertices
                }

                @inlinable
                public mutating func next() -> Vertex? {
                    while index < vertices.count {
                        let v = vertices[index]
                        index += 1
                        if v != vertex { return v }
                    }
                    return nil
                }
            }
        }

        @inlinable
        public func adjacentVertices(of vertex: Vertex) -> AdjacentVertices {
            AdjacentVertices(vertex: vertex, vertices: sources.contains(vertex) ? destinations.elements : [])
        }
    }

    // MARK: - EdgeLookupGraph

    extension CompleteGraph: EdgeLookupGraph {
        /// Returns the edge from `source` to `destination` if both vertices are in the graph
        /// and are distinct; returns `nil` for self-loops or unknown vertices.
        @inlinable
        public func edge(from source: Vertex, to destination: Vertex) -> SimpleEdge<Vertex>? {
            guard source != destination else { return nil }
            guard sources.contains(source) && destinations.contains(destination) else { return nil }
            return SimpleEdge(source: source, destination: destination)
        }
    }

    extension CompleteGraph: Sendable where Vertex: Sendable {}
    extension CompleteGraph.OutgoingEdges: Sendable where Vertex: Sendable {}
    extension CompleteGraph.OutgoingEdges.Iterator: Sendable where Vertex: Sendable {}
    extension CompleteGraph.IncomingEdges: Sendable where Vertex: Sendable {}
    extension CompleteGraph.IncomingEdges.Iterator: Sendable where Vertex: Sendable {}
    extension CompleteGraph.Edges: Sendable where Vertex: Sendable {}
    extension CompleteGraph.Edges.Iterator: Sendable where Vertex: Sendable {}
    extension CompleteGraph.AdjacentVertices: Sendable where Vertex: Sendable {}
    extension CompleteGraph.AdjacentVertices.Iterator: Sendable where Vertex: Sendable {}

#endif
