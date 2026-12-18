#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// A Welsh-Powell graph coloring algorithm.
    ///
    /// This algorithm sorts vertices by degree in descending order and then colors them,
    /// trying to assign the same color to as many non-adjacent vertices as possible.
    ///
    /// The vertex list and each outgoing row are consumed once, even with observation.
    /// Degree counts distinct neighbors in either direction. Parallel edges add a single coloring constraint.
    ///
    /// - Complexity: O(V log V + C(V + E)) expected time for C colors.
    public struct WelshPowellColoringAlgorithm<
        Graph: IncidenceGraph & VertexListGraph,
        Color: IntegerBasedColor
    > where Graph.VertexDescriptor: Hashable {

        /// An event emitted while Welsh-Powell coloring advances.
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

        /// Typed selectors for Welsh-Powell-coloring events.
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

        /// Creates a new Welsh-Powell coloring algorithm.
        @inlinable
        public init() {}

        /// Colors the graph using the Welsh-Powell algorithm.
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
            let (adjacency, edges) = graph.coloringIndex(over: listing, observed: observation != nil)
            let order = cancellation.sorted(listing) { first, second in
                observation?.receive(.vertexExamined(first))
                if !cancellation.hasRunOut { observation?.receive(.vertexExamined(second)) }
                return adjacency[first, default: []].count > adjacency[second, default: []].count
            }
            cancellation.forEach(order) { colors[$0] = nil }

            var count = 0
            var proper = true
            for (index, vertex) in order.enumerated() {
                guard !cancellation.hasRunOut else { break }
                let colored = colors[vertex] != nil
                guard !cancellation.hasRunOut else { break }
                if colored {
                    observation?.receive(.vertexSkipped(vertex: vertex, reason: "Already colored"))
                    continue
                }

                // Open a color class only when needed. A finite palette can end here.
                let color = Color(integerValue: count)
                count += 1
                for candidate in order[index...] {
                    guard !cancellation.hasRunOut else { break }
                    guard colors[candidate] == nil, !cancellation.hasRunOut else { continue }
                    observation?.receive(.vertexExamined(candidate))
                    if candidate != vertex, let observation {
                        cancellation.forEach(edges[candidate, default: []]) { observation.receive(.edgeExamined($0)) }
                    }
                    guard !cancellation.hasRunOut else { break }
                    let neighbors = adjacency[candidate, default: []]
                    if neighbors.contains(where: { cancellation.hasRunOut || colors[$0] == color }) { continue }
                    guard !cancellation.hasRunOut else { break }
                    if neighbors.contains(candidate) { proper = false }
                    colors[candidate] = color
                    guard !cancellation.hasRunOut else { break }
                    observation?.receive(.colorAssigned(vertex: candidate, color: color))
                }
            }
            return ColoringSummary(colorCount: count, isProper: proper && !cancellation.hasRunOut)
        }
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension WelshPowellColoringAlgorithm.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
