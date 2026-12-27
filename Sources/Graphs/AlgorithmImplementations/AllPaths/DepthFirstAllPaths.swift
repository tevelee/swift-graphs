#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import OrderedCollections

    extension AllPathsAlgorithm {
        /// Configures a depth-first search for all simple paths between two vertices.
        ///
        /// - Parameter maxLength: Optional maximum number of edges per path. Paths longer than
        ///   this are pruned during traversal. Pass `nil` (the default) for no limit.
        /// - Returns: A strategy that enumerates paths lazily in depth-first order.
        @inlinable
        public static func dfs<G>(maxLength: Int? = nil) -> Self where Self == DepthFirstAllPaths<G>, Graph == G {
            .init(maxLength: maxLength)
        }

        /// The same strategy as `dfs(maxLength:)`, spelled out.
        @inlinable
        public static func depthFirst<G>(maxLength: Int? = nil) -> Self where Self == DepthFirstAllPaths<G>, Graph == G {
            .init(maxLength: maxLength)
        }
    }

    /// A candidate extension of the current simple path. Depth includes the proposed edge.
    public struct PathExtension<Vertex, Edge> {
        /// The last vertex already on the path.
        public let from: Vertex
        /// The proposed destination.
        public let to: Vertex
        /// The incoming edge at the current vertex, absent at the source.
        public let previousEdge: Edge?
        /// The outgoing edge under consideration.
        public let edge: Edge
        /// The proposed number of edges.
        public let depth: Int
        @usableFromInline init(from: Vertex, to: Vertex, previousEdge: Edge?, edge: Edge, depth: Int) {
            self.from = from
            self.to = to
            self.previousEdge = previousEdge
            self.edge = edge
            self.depth = depth
        }
    }

    extension PathExtension: Sendable where Vertex: Sendable, Edge: Sendable {}

    /// Finds every simple path between two vertices depth first. A query returns ``SimplePaths``.
    public struct DepthFirstAllPaths<Graph: IncidenceGraph>: AllPathsAlgorithm where Graph.VertexDescriptor: Hashable {
        @usableFromInline
        let maxLength: Int?
        @usableFromInline var permits: ((PathExtension<Graph.VertexDescriptor, Graph.EdgeDescriptor>) -> Bool)?

        /// Creates a strategy that skips paths with more than `maxLength` edges, or finds all of them if it is `nil`.
        @inlinable
        public init(maxLength: Int? = nil) {
            self.maxLength = maxLength
        }

        /// Prunes an extension before yielding or descending. Repeated rules all have to pass.
        @inlinable
        public func allowingTraversal(_ rule: @escaping (PathExtension<Graph.VertexDescriptor, Graph.EdgeDescriptor>) -> Bool) -> Self {
            var copy = self
            let cancellation = GraphCancellation(Graph.self)
            copy.permits = { [permits] step in
                (permits?(step) ?? true) && !cancellation.hasRunOut && rule(step)
            }
            return copy
        }

        @inlinable
        public func allPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> SimplePaths<Graph> {
            var sequence = SimplePaths(graph: graph, source: source, destination: destination, maxLength: maxLength)
            sequence.permits = permits
            return sequence
        }
    }

    extension DepthFirstAllPaths: AlgorithmObserving {
        /// A proposed step that passed the depth and cycle checks, before traversal rules run.
        public typealias Event = PathExtension<Graph.VertexDescriptor, Graph.EdgeDescriptor>
    }

    /// The simple paths between two vertices. The search advances as you read them.
    /// When outgoing edges may be single-pass, the iterator retains edges as it reads
    /// them so that distinct paths can share a suffix. This takes up to O(V + E) space.
    public struct SimplePaths<Graph: IncidenceGraph>: Sequence where Graph.VertexDescriptor: Hashable {
        /// The vertices of the searched graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edges of the searched graph.
        public typealias Edge = Graph.EdgeDescriptor

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let source: Vertex
        @usableFromInline
        let destination: Vertex
        /// Maximum number of edges allowed in any returned path. `nil` means unlimited.
        @usableFromInline
        let maxLength: Int?
        @usableFromInline var permits: ((PathExtension<Graph.VertexDescriptor, Graph.EdgeDescriptor>) -> Bool)?

        /// Creates a sequence of the simple paths between two vertices.
        @inlinable
        public init(graph: Graph, source: Vertex, destination: Vertex, maxLength: Int? = nil) {
            self.graph = graph
            self.source = source
            self.destination = destination
            self.maxLength = maxLength
        }

        @inlinable
        public func makeIterator() -> Iterator {
            var iterator = Iterator(graph: graph, source: source, destination: destination, maxLength: maxLength)
            iterator.permits = permits
            return iterator
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline
            let graph: Graph
            @usableFromInline
            let destination: Vertex
            @usableFromInline
            let maxLength: Int?
            @usableFromInline var permits: ((PathExtension<Graph.VertexDescriptor, Graph.EdgeDescriptor>) -> Bool)?

            @usableFromInline let cancellation = GraphCancellation(Graph.self)

            @usableFromInline let rows = SearchRows<Graph>.forReopening()

            // The path already stores each frame's vertex. Only one of these
            // stacks is used, so stored graphs keep their native iterator size.
            @usableFromInline var direct: [Graph.OutgoingEdges.Iterator] = []
            @usableFromInline var replay: [SearchRows<Graph>.Edges] = []

            @inlinable
            mutating func descend(to vertex: Vertex) {
                visited.insert(vertex)
                guard !cancellation.hasRunOut else { return }
                pathVertices.append(vertex)
                if let rows {
                    replay.append(rows.edges(of: vertex, in: graph, cancellation: cancellation))
                } else {
                    direct.append(graph.outgoingEdges(of: vertex).makeIterator())
                }
            }

            @usableFromInline
            var visited: Set<Vertex> = []

            @usableFromInline
            var pathVertices: [Vertex] = []

            @usableFromInline
            var pathEdges: [Edge] = []

            @inlinable
            init(graph: Graph, source: Vertex, destination: Vertex, maxLength: Int? = nil) {
                self.graph = graph
                self.destination = destination
                self.maxLength = maxLength

                // Every result, including a cycle back to the source, needs an edge.
                if let maxLength, maxLength <= 0 { return }
                guard !cancellation.hasRunOut else { return }
                descend(to: source)
            }

            @inlinable
            public mutating func next() -> GraphPath<Vertex, Edge>? {
                while !pathVertices.isEmpty, !cancellation.hasRunOut {
                    let index = pathVertices.count - 1
                    let candidate = rows == nil ? direct[index].next() : replay[index].next()
                    guard !cancellation.hasRunOut else { break }
                    guard let edge = candidate else {
                        if rows == nil { direct.removeLast() } else { replay.removeLast() }
                        visited.remove(pathVertices.removeLast())
                        if !pathEdges.isEmpty {
                            pathEdges.removeLast()
                        }
                        continue
                    }

                    guard let neighbor = graph.destination(of: edge), !cancellation.hasRunOut else { continue }

                    let nextEdgeCount = pathEdges.count + 1

                    guard let reached = cancellation.checkedRead(neighbor == destination) else { break }
                    if !reached {
                        if nextEdgeCount == maxLength || visited.contains(neighbor) { continue }
                        guard !cancellation.hasRunOut else { break }
                    }
                    if let permits, !permits(.init(from: pathVertices[index], to: neighbor, previousEdge: pathEdges.last, edge: edge, depth: nextEdgeCount)) {
                        continue
                    }
                    guard !cancellation.hasRunOut else { break }
                    if reached {
                        let path = GraphPath(
                            source: pathVertices.first!,
                            destination: destination,
                            vertices: pathVertices + [destination],
                            edges: pathEdges + [edge]
                        )
                        return path
                    }

                    pathEdges.append(edge)
                    descend(to: neighbor)
                }

                direct.removeAll()
                replay.removeAll()
                pathVertices.removeAll()
                return nil
            }
        }
    }

    extension SimplePaths: AlgorithmObservationSequence {
        /// The proposed step reported by the depth-first strategy.
        public typealias Event = DepthFirstAllPaths<Graph>.Event

        /// Reports each proposed step before applying any traversal rules.
        /// Starting an iterator does not report a step until the caller requests a path.
        @inlinable
        public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
            var iterator = makeIterator()
            guard let observation else { return iterator }
            let cancellation = iterator.cancellation
            iterator.permits = { [permits] step in
                observation.receive(step)
                return !cancellation.hasRunOut && (permits?(step) ?? true)
            }
            return iterator
        }
    }
#endif
