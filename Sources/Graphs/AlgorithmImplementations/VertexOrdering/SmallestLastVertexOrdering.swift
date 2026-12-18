#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Smallest Last Vertex Ordering algorithm.
    ///
    /// This algorithm orders vertices by repeatedly removing the vertex with the smallest degree
    /// and placing it last in the sequence. This ordering is particularly effective for graph
    /// coloring algorithms as it tends to reduce the number of colors needed.
    ///
    /// Initial degrees and subsequent removals use the same incidences. Parallel edges
    /// count separately and a loop contributes two to its vertex’s degree.
    ///
    /// - Complexity: O((V + E) log(V + E)) time and O(V + E) space.
    public struct SmallestLastVertexOrderingAlgorithm<
        Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph
    > where Graph.VertexDescriptor: Hashable {

        /// An event emitted while smallest-last vertex ordering advances.
        public enum Event {
            /// A vertex was examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// A vertex was removed with its current degree.
            case vertexRemoved(vertex: Graph.VertexDescriptor, degree: Int)
            /// A vertex's degree was updated.
            case degreeUpdated(vertex: Graph.VertexDescriptor, oldDegree: Int, newDegree: Int)
        }

        /// Typed selectors for smallest-last ordering events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects removed vertices and their degrees.
            public static var vertexRemoved: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, degree: Int)> {
                .init {
                    guard case .vertexRemoved(let vertex, let degree) = $0 else { return nil }
                    return (vertex, degree)
                }
            }

            /// Selects vertex-degree updates.
            public static var degreeUpdated: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, oldDegree: Int, newDegree: Int)> {
                .init {
                    guard case .degreeUpdated(let vertex, let oldDegree, let newDegree) = $0 else { return nil }
                    return (vertex, oldDegree, newDegree)
                }
            }
        }

        /// Creates a new Smallest Last Vertex Ordering algorithm.
        @inlinable
        public init() {}

        /// Orders vertices using the Smallest Last Vertex algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to order vertices for
        ///   - observation: An optional algorithm observation.
        /// - Returns: An array of vertex descriptors in the computed order
        @inlinable
        public func orderVertices(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Graph.VertexDescriptor] {
            if Graph.self is any StoredIncidences.Type {
                return orderRows(in: graph, observation: observation)
            }
            // Counting a degree may consume the very row needed at removal.
            return orderRows(in: graph.memoized(), observation: observation)
        }

        @inlinable
        func orderRows<Rows: IncidenceGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor> & BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor] {
            let vertices = OrderedSet(graph.vertices())
            var degrees = IndexedPropertyMap<Int, Int?>(count: vertices.count, repeating: nil)
            var queue = PriorityQueue<VertexPriority>()
            var ordering: [Graph.VertexDescriptor] = []
            let isUndirected = graph.isUndirected
            for (index, vertex) in vertices.enumerated() {
                let degree = graph.degree(of: vertex, isUndirected: isUndirected)
                degrees[index] = degree
                queue.enqueue(.init(index: index, degree: degree))
            }

            while ordering.count < vertices.count, !graph.hasRunOut, let entry = queue.dequeue() {
                guard let minDegree = degrees[entry.index] else { continue }
                let vertexToRemove = vertices[entry.index]
                observation?.receive(.vertexExamined(vertexToRemove))
                observation?.receive(.vertexRemoved(vertex: vertexToRemove, degree: minDegree))
                degrees[entry.index] = nil
                ordering.append(vertexToRemove)

                func removeIncidence(at neighbor: Graph.VertexDescriptor) {
                    guard let index = vertices.firstIndex(of: neighbor), let oldDegree = degrees[index] else { return }
                    let newDegree = oldDegree - 1
                    degrees[index] = newDegree
                    queue.enqueue(.init(index: index, degree: newDegree))
                    observation?.receive(.degreeUpdated(vertex: neighbor, oldDegree: oldDegree, newDegree: newDegree))
                }
                for neighbor in graph.successors(of: vertexToRemove) {
                    removeIncidence(at: neighbor)
                }
                if !isUndirected {
                    for neighbor in graph.predecessors(of: vertexToRemove) {
                        removeIncidence(at: neighbor)
                    }
                }
            }

            // Reverse to get smallest-last ordering
            return ordering.reversed()
        }
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension SmallestLastVertexOrderingAlgorithm.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }
#endif
