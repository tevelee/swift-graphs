#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections
#endif

/// A greedy graph coloring algorithm.
///
/// This algorithm colors vertices one by one, assigning each vertex the smallest
/// available color that doesn't conflict with its already colored neighbors.
///
/// The vertex list and each outgoing row are consumed once.
/// - Complexity: O(V + E) expected time and space with constant-time property access.
#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
public struct GreedyColoring<
    Graph: IncidenceGraph & VertexListGraph,
    Color: IntegerBasedColor
>: Sendable where Graph.VertexDescriptor: Hashable {

    /// An event emitted while greedy coloring advances.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A vertex was examined.
        case vertexExamined(Graph.VertexDescriptor)
        /// An edge was examined.
        case edgeExamined(Graph.EdgeDescriptor)
        /// A color was assigned to a vertex.
        case colorAssigned(vertex: Graph.VertexDescriptor, color: Color)
    }

    /// Typed selectors for greedy-coloring events.
    public enum EventCases {
        /// Selects examined vertices.
        public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
            .vertexExamined
        }

        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Graph.EdgeDescriptor> {
            .edgeExamined
        }

        /// Selects assigned colors.
        public static var colorAssigned: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, color: Color)> {
            .colorAssigned
        }
    }

    /// Creates a new greedy coloring algorithm.
    @inlinable
    public init() {}
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension GreedyColoring: ColoringAlgorithm {
        /// Colors the graph using the greedy algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to color.
        ///   - observation: An optional algorithm observation.
        /// - Returns: The graph coloring result.
        @inlinable
        public func coloring(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> GraphColoring<Graph.VertexDescriptor, Color> {
            GraphColoring { colors in
                coloring(in: graph, storingIn: &colors, observation: observation)
            }
        }

        @inlinable
        public func coloring(
            in graph: Graph,
            storingIn colors: inout some MutablePropertyMap<Graph.VertexDescriptor, Color?>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> ColoringSummary {
            let cancellation = GraphCancellation(Graph.self)
            let vertices = graph.vertexIndex().descriptors.elements
            let index = graph.coloringIndex(over: vertices, observed: observation != nil)
            return graph.greedyColor(
                in: vertices,
                storingIn: &colors,
                sameVertex: ==,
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

    extension GreedyColoring.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Color: Sendable {}
#else
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension GreedyColoring: ColoringAlgorithm {
        public func coloring(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphColoring<Graph.VertexDescriptor, Color> { disabledTrait() }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension GreedyColoring.Event: VertexExaminedEvent, EdgeExaminedEvent, ColorAssignedEvent {
    @inlinable
    public static func colorAssignment(from event: Self) -> (vertex: Graph.VertexDescriptor, color: Color)? {
        guard case .colorAssigned(let vertex, let color) = event else { return nil }
        return (vertex, color)
    }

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
