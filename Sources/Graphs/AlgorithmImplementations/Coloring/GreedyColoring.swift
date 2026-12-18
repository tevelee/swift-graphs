#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// A greedy graph coloring algorithm.
    ///
    /// This algorithm colors vertices one by one, assigning each vertex the smallest
    /// available color that doesn't conflict with its already colored neighbors.
    ///
    /// The vertex list and each outgoing row are consumed once.
    /// - Complexity: O(V + E) expected time and space with constant-time property access.
    public struct GreedyColoringAlgorithm<
        Graph: IncidenceGraph & VertexListGraph,
        Color: IntegerBasedColor
    > where Graph.VertexDescriptor: Hashable {

        /// An event emitted while greedy coloring advances.
        public enum Event {
            /// A vertex was examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// An edge was examined.
            case edgeExamined(Graph.EdgeDescriptor)
            /// A color was assigned to a vertex.
            case colorAssigned(vertex: Graph.VertexDescriptor, color: Color)
            /// A vertex was skipped for the given reason.
            case vertexSkipped(vertex: Graph.VertexDescriptor, reason: String)
        }

        /// Typed selectors for greedy-coloring events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Graph.EdgeDescriptor> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects assigned colors.
            public static var colorAssigned: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, color: Color)> {
                .init {
                    guard case .colorAssigned(let vertex, let color) = $0 else { return nil }
                    return (vertex, color)
                }
            }

            /// Selects skipped vertices and their reasons.
            public static var vertexSkipped: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, reason: String)> {
                .init {
                    guard case .vertexSkipped(let vertex, let reason) = $0 else { return nil }
                    return (vertex, reason)
                }
            }
        }

        /// Creates a new greedy coloring algorithm.
        @inlinable
        public init() {}

        /// Colors the graph using the greedy algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to color.
        ///   - observation: An optional algorithm observation.
        /// - Returns: The graph coloring result.
        @inlinable
        public func color(
            graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> GraphColoring<Graph.VertexDescriptor, Color> {
            GraphColoring { colors in
                color(graph: graph, storingIn: &colors, observation: observation)
            }
        }

        @inlinable
        public func color(
            graph: Graph,
            storingIn colors: inout some MutablePropertyMap<Graph.VertexDescriptor, Color?>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> ColoringSummary {
            let cancellation = GraphCancellation(Graph.self)
            let vertices = cancellation.collected(graph.vertices())
            let index = graph.coloringIndex(over: vertices, observed: observation != nil)
            return graph.greedyColor(
                in: vertices,
                storingIn: &colors,
                neighbors: { vertex in
                    if let observation {
                        observation.receive(.vertexExamined(vertex))
                        cancellation.forEach(index.edges[vertex, default: []]) { observation.receive(.edgeExamined($0)) }
                    }
                    return index.neighbors[vertex, default: []]
                },
                assigned: { observation?.receive(.colorAssigned(vertex: $0, color: $1)) }
            )
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension GreedyColoringAlgorithm.Event: VertexExaminedEvent, EdgeExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif
