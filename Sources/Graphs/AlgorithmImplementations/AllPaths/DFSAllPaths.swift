#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import OrderedCollections

    extension AllPathsAlgorithm {
        /// Configures a depth-first search for all simple paths between two vertices.
        ///
        /// - Parameter maxLength: Optional maximum number of edges per path. Paths longer than
        ///   this are pruned during traversal. Pass `nil` (the default) for no limit.
        /// - Returns: A strategy that enumerates paths lazily in depth-first order.
        @inlinable
        public static func dfs<G>(maxLength: Int? = nil) -> Self where Self == DFSAllPathsAlgorithm<G>, Graph == G {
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

    /// An algorithm factory that produces a DFS-based sequence of all paths.
    public struct DFSAllPathsAlgorithm<Graph: IncidenceGraph>: AllPathsAlgorithm where Graph.VertexDescriptor: Hashable {
        @usableFromInline
        let maxLength: Int?
        @usableFromInline var permits: ((PathExtension<Graph.VertexDescriptor, Graph.EdgeDescriptor>) -> Bool)?

        @inlinable
        public init(maxLength: Int? = nil) {
            self.maxLength = maxLength
        }

        /// Prunes an extension before yielding or descending. Repeated rules all have to pass.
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
        ) -> DFSAllPaths<Graph> {
            var sequence = DFSAllPaths(graph: graph, source: source, destination: destination, maxLength: maxLength)
            sequence.permits = permits
            return sequence
        }
    }

    /// A sequence that lazily finds all simple paths between two vertices using Depth-First Search.
    public struct DFSAllPaths<Graph: IncidenceGraph>: Sequence where Graph.VertexDescriptor: Hashable {
        public typealias Vertex = Graph.VertexDescriptor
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

            // Stack holds the vertex and the iterator for its outgoing edges
            @usableFromInline
            struct StackFrame {
                @usableFromInline
                let vertex: Vertex
                @usableFromInline
                var edges: Graph.OutgoingEdges.Iterator

                @inlinable
                init(vertex: Vertex, edges: Graph.OutgoingEdges.Iterator) {
                    self.vertex = vertex
                    self.edges = edges
                }
            }

            @usableFromInline
            var stack: [StackFrame] = []

            @usableFromInline
            var visited: Set<Vertex> = []

            @usableFromInline
            var pathVertices: [Vertex] = []

            @usableFromInline
            var pathEdges: [Edge] = []

            @inlinable
            public init(graph: Graph, source: Vertex, destination: Vertex, maxLength: Int? = nil) {
                self.graph = graph
                self.destination = destination
                self.maxLength = maxLength

                // Every result, including a cycle back to the source, needs an edge.
                if let maxLength, maxLength <= 0 { return }
                guard !cancellation.hasRunOut else { return }
                let edges = graph.outgoingEdges(of: source).makeIterator()
                self.stack.append(StackFrame(vertex: source, edges: edges))
                self.visited.insert(source)
                self.pathVertices.append(source)
            }

            @inlinable
            public mutating func next() -> Path<Vertex, Edge>? {
                while !stack.isEmpty, !cancellation.hasRunOut {
                    // Get reference to current frame to mutate iterator
                    let index = stack.count - 1

                    guard let edge = stack[index].edges.next() else {
                        // No more edges for this vertex, backtrack
                        let popped = stack.removeLast()
                        visited.remove(popped.vertex)
                        pathVertices.removeLast()
                        if !pathEdges.isEmpty {
                            pathEdges.removeLast()
                        }
                        continue
                    }

                    guard !cancellation.hasRunOut, let neighbor = graph.destination(of: edge), !cancellation.hasRunOut else { continue }

                    let nextEdgeCount = pathEdges.count + 1

                    if neighbor != destination && (visited.contains(neighbor) || nextEdgeCount == maxLength) { continue }
                    if let permits, !permits(.init(from: stack[index].vertex, to: neighbor, previousEdge: pathEdges.last, edge: edge, depth: nextEdgeCount)) {
                        continue
                    }
                    guard !cancellation.hasRunOut else { break }
                    if neighbor == destination {
                        let path = Path(
                            source: pathVertices.first!,
                            destination: destination,
                            vertices: pathVertices + [destination],
                            edges: pathEdges + [edge]
                        )
                        return path
                    }

                    visited.insert(neighbor)
                    pathVertices.append(neighbor)
                    pathEdges.append(edge)
                    let neighborEdges = graph.outgoingEdges(of: neighbor).makeIterator()
                    stack.append(StackFrame(vertex: neighbor, edges: neighborEdges))
                }

                stack.removeAll()
                return nil
            }
        }
    }
#endif
