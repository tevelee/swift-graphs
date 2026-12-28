#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import HeapModule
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
    public struct SmallestLastVertexOrdering<
        Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph
    >: Sendable where Graph.VertexDescriptor: Hashable {

        /// An event emitted while smallest-last vertex ordering advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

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
                .vertexExamined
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
        public func vertexOrder(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Graph.VertexDescriptor] {
            if Graph.self is any StoredIncidences.Type {
                // Both directions are already stored. Calling the removal loop
                // directly lets a client specialize it for the concrete graph.
                return orderPreparedRows(in: graph, observation: observation)
            }
            // Counting a degree may consume the very row needed at removal.
            return orderRows(in: graph.memoized(), observation: observation)
        }

        @inlinable
        func orderPreparedRows<Rows: IncidenceGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor> & BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor] {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return [] }
            let isUndirected = graph.isUndirected
            guard !cancellation.hasRunOut else { return [] }
            let vertices = UniqueElements(graph.vertices())
            guard !cancellation.hasRunOut else { return [] }
            var degrees = IndexedPropertyMap<Int, Int?>(count: vertices.count, repeating: nil)
            var queue = Heap<VertexPriority>()
            var ordering: [Graph.VertexDescriptor] = []
            for (index, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return [] }
                let degree = graph.degree(of: vertex, isUndirected: isUndirected, cancellation: cancellation)
                degrees[index] = degree
                queue.insert(.init(index: index, degree: degree))
            }

            while ordering.count < vertices.count, !cancellation.hasRunOut, let entry = queue.popMin() {
                guard let minDegree = degrees[entry.index] else { continue }
                let vertexToRemove = vertices[entry.index]
                observation?.receive(.vertexExamined(vertexToRemove))
                guard !cancellation.hasRunOut else { return [] }
                observation?.receive(.vertexRemoved(vertex: vertexToRemove, degree: minDegree))
                guard !cancellation.hasRunOut else { return [] }
                degrees[entry.index] = nil
                ordering.append(vertexToRemove)

                // Rows still contain earlier removals. Once all live incidences
                // have been processed, the rest cannot change another degree.
                guard minDegree > 0, ordering.count < vertices.count else { continue }
                var remaining = minDegree
                func removeIncidence(at neighbor: Graph.VertexDescriptor) {
                    guard !cancellation.hasRunOut, let index = vertices.firstIndex(of: neighbor), let oldDegree = degrees[index] else { return }
                    remaining -= 1
                    let newDegree = oldDegree - 1
                    degrees[index] = newDegree
                    queue.insert(.init(index: index, degree: newDegree))
                    observation?.receive(.degreeUpdated(vertex: neighbor, oldDegree: oldDegree, newDegree: newDegree))
                }
                for neighbor in graph.successors(of: vertexToRemove) {
                    removeIncidence(at: neighbor)
                    if remaining == 0 { break }
                }
                guard !cancellation.hasRunOut else { return [] }
                if !isUndirected && remaining > 0 {
                    for neighbor in graph.predecessors(of: vertexToRemove) {
                        removeIncidence(at: neighbor)
                        if remaining == 0 { break }
                    }
                }
            }

            guard !cancellation.hasRunOut else { return [] }
            // Reverse to get smallest-last ordering
            return ordering.reversed()
        }
    }

    extension SmallestLastVertexOrdering.Event: Sendable where Graph.VertexDescriptor: Sendable {}

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension SmallestLastVertexOrdering.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }
#endif
