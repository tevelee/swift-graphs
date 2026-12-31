#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import HeapModule
    import OrderedCollections
#endif

/// A DSatur (Degree of Saturation) graph coloring algorithm.
///
/// This algorithm colors vertices based on their saturation degree (number of different colors
/// used by adjacent vertices) and degree. It tends to produce better colorings than greedy algorithms.
///
/// The vertex list and each outgoing row are consumed once, even with observation.
/// Degree counts distinct neighbors in either direction. Parallel edges add a single coloring constraint.
///
/// - Complexity: O((V + E) log(V + E)) expected time and O(V + E) space.
#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
public struct DSatur<
    Graph: IncidenceGraph & VertexListGraph,
    Color: IntegerBasedColor
> where Graph.VertexDescriptor: Hashable {

    /// An event emitted while DSatur coloring advances.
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

    /// Typed selectors for DSatur-coloring events.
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

    @usableFromInline var tieBreak: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)?

    /// Resolves equal saturation and degree with a strict weak ordering. Remaining ties retain vertex order.
    @inlinable
    public func breakingTies(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        var copy = self
        copy.tieBreak = precedes
        return copy
    }

    /// Creates a new DSatur coloring algorithm.
    @inlinable
    public init() {}
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension DSatur: ColoringAlgorithm {
        /// Colors the graph using the DSatur algorithm.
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
            let vertices = tieBreak.map { cancellation.sorted(listing, by: $0) } ?? listing
            let (adjacency, edges) = graph.coloringIndex(over: listing, observed: observation != nil)
            var pending: [Graph.VertexDescriptor: (index: Int, degree: Int, unavailable: Set<Color>)] = [:]
            pending.reserveCapacity(vertices.count)
            var queue = Heap<VertexPriority>()
            for (index, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { break }
                let degree = adjacency[vertex, default: []].count
                pending[vertex] = (index, degree, [])
                guard !cancellation.hasRunOut else { break }
                observation?.receive(.vertexExamined(vertex))
                // The queue takes the minimum, so prefer larger degrees on equal saturation.
                queue.insert(.init(index: index, degree: -degree))
            }

            var count = 0
            var proper = true
            while !pending.isEmpty, !cancellation.hasRunOut, let entry = queue.popMin() {
                let vertex = vertices[entry.index]
                guard !cancellation.hasRunOut else { break }
                // Removing the saturation set also invalidates older queue entries.
                guard let state = pending.removeValue(forKey: vertex), !cancellation.hasRunOut else { continue }
                if count > 0, let observation {
                    observation.receive(.vertexExamined(vertex))
                    cancellation.forEach(edges[vertex, default: []]) { observation.receive(.edgeExamined($0)) }
                }

                guard !cancellation.hasRunOut else { break }
                // The pending state tracks saturation. Write the output once, in assignment
                // order, including nil when the palette runs out.
                let choice = state.unavailable.firstAvailableColor(checking: cancellation)
                guard !cancellation.hasRunOut else { break }
                colors[vertex] = choice?.color
                guard !cancellation.hasRunOut else { break }
                guard let (color, number) = choice else {
                    proper = false
                    continue
                }
                count = max(count, number + 1)
                observation?.receive(.colorAssigned(vertex: vertex, color: color))

                for neighbor in adjacency[vertex, default: []] {
                    guard !cancellation.hasRunOut else { break }
                    if neighbor == vertex { proper = false }
                    guard let slot = pending.index(forKey: neighbor),
                        pending.values[slot].unavailable.insert(color).inserted
                    else { continue }
                    let next = pending[slot].value
                    queue.insert(.init(index: next.index, degree: -next.degree, saturation: next.unavailable.count))
                }
            }
            return ColoringSummary(colorCount: count, isProper: proper && !cancellation.hasRunOut)
        }
    }

    extension DSatur.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Color: Sendable {}
#else
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension DSatur: ColoringAlgorithm {
        public func coloring(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphColoring<Graph.VertexDescriptor, Color> { disabledTrait() }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension DSatur.Event: VertexExaminedEvent, EdgeExaminedEvent, ColorAssignedEvent {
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
