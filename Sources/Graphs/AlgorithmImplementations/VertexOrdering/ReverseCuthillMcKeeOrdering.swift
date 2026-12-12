#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Reverse Cuthill-McKee Ordering algorithm.
    ///
    /// This algorithm reorders the vertices of a graph to reduce the bandwidth of its adjacency matrix.
    /// It uses breadth-first search starting from a vertex with minimum degree, enqueuing adjacent
    /// vertices in order of increasing degree. The reverse ordering often produces better results
    /// with less fill-in during matrix operations.
    ///
    /// Bandwidth depends only on which vertices are joined, so edges are followed in both directions, and a
    /// vertex's degree is its number of neighbors. Parallel edges and loops do not change the ordering.
    ///
    /// - Complexity: O(V + E log D), where D is the largest number of neighbors of a vertex.
    public struct ReverseCuthillMcKeeOrderingAlgorithm<
        Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph
    > where Graph.VertexDescriptor: Hashable {

        /// An event emitted while Reverse Cuthill-McKee ordering advances.
        public enum Event {
            /// Ordering of a connected component started from a vertex.
            case componentStarted(Graph.VertexDescriptor)
            /// A vertex was examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// A vertex was enqueued with its number of neighbors.
            case vertexEnqueued(vertex: Graph.VertexDescriptor, degree: Int)
            /// A vertex was dequeued.
            case vertexDequeued(Graph.VertexDescriptor)
        }

        /// Typed selectors for Reverse Cuthill-McKee events.
        public enum EventCases {
            /// Selects component starts.
            public static var componentStarted: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .componentStarted(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects enqueued vertices and their degrees.
            public static var vertexEnqueued: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, degree: Int)> {
                .init {
                    guard case .vertexEnqueued(let vertex, let degree) = $0 else { return nil }
                    return (vertex, degree)
                }
            }

            /// Selects dequeued vertices.
            public static var vertexDequeued: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexDequeued(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// Creates a new Reverse Cuthill-McKee Ordering algorithm.
        @inlinable
        public init() {}

        /// Orders vertices using the Reverse Cuthill-McKee algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to order vertices for
        ///   - observation: An optional algorithm observation.
        /// - Returns: An array of vertex descriptors in the computed order
        @inlinable
        public func orderVertices(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> [Graph.VertexDescriptor] {
            let vertices = Array(graph.vertices())
            var neighbors: [Graph.VertexDescriptor: OrderedSet<Graph.VertexDescriptor>] = [:]
            for vertex in vertices {
                var adjacent = OrderedSet(graph.successors(of: vertex))
                adjacent.formUnion(graph.predecessors(of: vertex))
                adjacent.remove(vertex)
                neighbors[vertex] = adjacent
            }

            var visited = Set<Graph.VertexDescriptor>()
            var ordering: [Graph.VertexDescriptor] = []

            // Process each connected component from a vertex of minimum degree in it. One pass orders `vertex`,
            // unless the graph stopped listing edges partway and shows some of them at one end only.
            for vertex in vertices {
                while !visited.contains(vertex) {
                    let component = cuthillMcKeeForComponent(
                        startingFrom: minimumDegreeVertex(connectedTo: vertex, neighbors: neighbors, excluding: visited),
                        neighbors: neighbors,
                        visited: &visited,
                        observation: observation
                    )
                    ordering.append(contentsOf: component)
                }
            }

            // Reverse the ordering for better bandwidth reduction
            return ordering.reversed()
        }

        /// The vertex of least degree among those joined to `vertex` outside `excluded`, the first found
        /// breadth-first on ties.
        @inlinable
        func minimumDegreeVertex(
            connectedTo vertex: Graph.VertexDescriptor,
            neighbors: [Graph.VertexDescriptor: OrderedSet<Graph.VertexDescriptor>],
            excluding excluded: Set<Graph.VertexDescriptor>
        ) -> Graph.VertexDescriptor {
            var found: Set<Graph.VertexDescriptor> = [vertex]
            var queue = [vertex]
            var index = 0
            var best = (vertex: vertex, degree: neighbors[vertex, default: []].count)
            while index < queue.count {
                let current = queue[index]
                index += 1
                let adjacent = neighbors[current, default: []]
                if adjacent.count < best.degree { best = (current, adjacent.count) }
                for neighbor in adjacent where !excluded.contains(neighbor) && found.insert(neighbor).inserted { queue.append(neighbor) }
            }
            return best.vertex
        }

        /// The component of `startVertex` in breadth-first order, with neighbors enqueued by increasing degree.
        @inlinable
        func cuthillMcKeeForComponent(
            startingFrom startVertex: Graph.VertexDescriptor,
            neighbors: [Graph.VertexDescriptor: OrderedSet<Graph.VertexDescriptor>],
            visited: inout Set<Graph.VertexDescriptor>,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor] {
            var queue = [startVertex]
            var index = 0
            visited.insert(startVertex)
            observation?.receive(.componentStarted(startVertex))

            while index < queue.count {
                let current = queue[index]
                index += 1
                observation?.receive(.vertexExamined(current))
                observation?.receive(.vertexDequeued(current))

                let enqueued = neighbors[current, default: []]
                    .filter { visited.insert($0).inserted }
                    .map { (vertex: $0, degree: neighbors[$0, default: []].count) }
                    .sorted { $0.degree < $1.degree }
                for (vertex, degree) in enqueued {
                    queue.append(vertex)
                    observation?.receive(.vertexEnqueued(vertex: vertex, degree: degree))
                }
            }

            return queue
        }
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ReverseCuthillMcKeeOrderingAlgorithm.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }
#endif
