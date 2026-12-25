#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import HeapModule
    import OrderedCollections

    /// A DSatur (Degree of Saturation) graph coloring algorithm.
    ///
    /// This algorithm colors vertices based on their saturation degree (number of different colors
    /// used by adjacent vertices) and degree. It tends to produce better colorings than greedy algorithms.
    ///
    /// The vertex list and each outgoing row are consumed once, even with observation.
    /// Degree counts distinct neighbors in either direction. Parallel edges add a single coloring constraint.
    ///
    /// - Complexity: O((V + E) log(V + E)) expected time and O(V + E) space.
    public struct DSaturColoringAlgorithm<
        Graph: IncidenceGraph & VertexListGraph,
        Color: IntegerBasedColor
    > where Graph.VertexDescriptor: Hashable {

        /// An event emitted while DSatur coloring advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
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

        /// Colors the graph using the DSatur algorithm.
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
            let listing = cancellation.collected(graph.vertices())
            let vertices = tieBreak.map { cancellation.sorted(listing, by: $0) } ?? listing
            let (adjacency, edges) = graph.coloringIndex(over: listing, observed: observation != nil)
            var pending: [Graph.VertexDescriptor: (index: Int, degree: Int, unavailable: Set<Color>)] = [:]
            pending.reserveCapacity(vertices.count)
            var queue = Heap<VertexPriority>()
            for (index, vertex) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { break }
                guard pending[vertex] == nil else { continue }
                let degree = adjacency[vertex, default: []].count
                pending[vertex] = (index, degree, [])
                colors[vertex] = nil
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
                let color = state.unavailable.firstAvailableColor()
                colors[vertex] = color
                guard !cancellation.hasRunOut else { break }
                count = max(count, color.integerValue + 1)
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

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension DSaturColoringAlgorithm.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
