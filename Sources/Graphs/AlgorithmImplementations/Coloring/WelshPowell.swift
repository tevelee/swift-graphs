#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections
#endif

/// A Welsh-Powell graph coloring algorithm.
///
/// This algorithm sorts vertices by degree in descending order and then colors them,
/// trying to assign the same color to as many non-adjacent vertices as possible.
///
/// The vertex list and each outgoing row are consumed once, even with observation.
/// Degree counts distinct neighbors in either direction. Parallel edges add a single coloring constraint.
///
/// - Complexity: O(V log V + E) expected time and O(V + E) space.
///   With observation, add the cost of emitting events for each candidate visit.
#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
public struct WelshPowell<
    Graph: IncidenceGraph & VertexListGraph,
    Color: IntegerBasedColor
>: Sendable where Graph.VertexDescriptor: Hashable {

    /// An event emitted while Welsh-Powell coloring advances.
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
        /// A vertex was skipped for the given reason.
        case vertexSkipped(vertex: Graph.VertexDescriptor, reason: String)
    }

    /// Typed selectors for Welsh-Powell-coloring events.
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

        /// Selects skipped vertices and their reasons.
        public static var vertexSkipped: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, reason: String)> {
            .init {
                guard case .vertexSkipped(let vertex, let reason) = $0 else { return nil }
                return (vertex, reason)
            }
        }
    }

    /// Creates a new Welsh-Powell coloring algorithm.
    @inlinable
    public init() {}
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension WelshPowell: ColoringAlgorithm {
        /// Colors the graph using the Welsh-Powell algorithm.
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
            let listing = graph.vertexIndex().descriptors.elements
            let (adjacency, edges) = graph.coloringIndex(over: listing, observed: observation != nil)
            let ranked = listing.lazy.map { (vertex: $0, degree: adjacency[$0, default: []].count) }
            let order = cancellation.sorted(ranked) { first, second in
                observation?.receive(.vertexExamined(first.vertex))
                if !cancellation.hasRunOut { observation?.receive(.vertexExamined(second.vertex)) }
                return first.degree > second.degree
            }
            cancellation.forEach(order) { colors[$0.vertex] = nil }

            var pending = Array(order.indices)
            var blocked: [Graph.VertexDescriptor: Int] = [:]
            var count = 0
            var proper = true
            for index in order.indices {
                guard !cancellation.hasRunOut else { break }
                guard pending.first == index else {
                    observation?.receive(.vertexSkipped(vertex: order[index].vertex, reason: "Already colored"))
                    continue
                }

                // Open a color class only when needed. The vertices left over stay uncolored if the palette ends here.
                guard let color = Color(integerValue: count) else {
                    proper = false
                    break
                }
                count += 1
                var deferred = 0
                for position in pending.indices {
                    guard !cancellation.hasRunOut else { break }
                    let candidateIndex = pending[position]
                    let candidate = order[candidateIndex].vertex
                    observation?.receive(.vertexExamined(candidate))
                    if candidateIndex != index, let observation {
                        cancellation.forEach(edges[candidate, default: []]) { observation.receive(.edgeExamined($0)) }
                    }
                    guard !cancellation.hasRunOut else { break }

                    // Compact the remaining candidates in place. Each deferral
                    // needs a distinct neighbor assigned in this color class.
                    if blocked[candidate] == count {
                        pending[deferred] = candidateIndex
                        deferred += 1
                        continue
                    }
                    colors[candidate] = color
                    guard !cancellation.hasRunOut else { break }
                    observation?.receive(.colorAssigned(vertex: candidate, color: color))
                    cancellation.forEach(adjacency[candidate, default: []]) { neighbor in
                        if neighbor == candidate { proper = false }
                        blocked[neighbor] = count
                    }
                }
                pending.removeLast(pending.count - deferred)
            }
            return ColoringSummary(colorCount: count, isProper: proper && !cancellation.hasRunOut)
        }
    }

    extension WelshPowell.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Color: Sendable {}
#else
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension WelshPowell: ColoringAlgorithm {
        public func coloring(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphColoring<Graph.VertexDescriptor, Color> { disabledTrait() }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension WelshPowell.Event: VertexExaminedEvent, EdgeExaminedEvent, ColorAssignedEvent {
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
