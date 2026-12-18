#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Sequential Vertex Coloring algorithm that uses vertex ordering.
    ///
    /// This algorithm assigns colors to vertices in a specific order, ensuring that no two
    /// adjacent vertices share the same color. The efficiency and effectiveness of this method
    /// is heavily influenced by the chosen vertex ordering.
    ///
    /// Built-in orderings share incidence rows with the coloring pass. A custom ordering
    /// receives the original graph and must leave the rows available for coloring.
    ///
    /// - Complexity: O(V + E) expected time after ordering. Holding rows for reuse
    ///   can require O(V + E) space when the graph does not store them directly.
    public struct SequentialVertexColoringAlgorithm<
        Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph,
        Color: IntegerBasedColor
    > where Graph.VertexDescriptor: Hashable {

        /// An event emitted while sequential vertex coloring advances.
        public enum Event {
            /// A vertex was examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// An edge was examined.
            case edgeExamined(Graph.EdgeDescriptor)
            /// A color was assigned to a vertex.
            case colorAssigned(vertex: Graph.VertexDescriptor, color: Color)
            /// A vertex was skipped for the given reason.
            case vertexSkipped(vertex: Graph.VertexDescriptor, reason: String)
            /// The configured vertex-ordering algorithm was selected.
            case orderingSelected
        }

        /// Typed selectors for sequential-coloring events.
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

            /// Selects the chosen vertex-ordering algorithm.
            public static var orderingSelected: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .orderingSelected = $0 else { return nil }
                    return ()
                }
            }
        }

        /// The vertex ordering algorithm to use.
        @usableFromInline
        let orderingAlgorithm: any VertexOrderingAlgorithm<Graph>

        /// Creates a new Sequential Vertex Coloring algorithm.
        ///
        /// - Parameter orderingAlgorithm: The vertex ordering algorithm to use
        @inlinable
        public init(using orderingAlgorithm: some VertexOrderingAlgorithm<Graph>) {
            self.orderingAlgorithm = orderingAlgorithm
        }

        /// Colors the graph using the sequential vertex coloring algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to color
        ///   - observation: An optional algorithm observation.
        /// - Returns: The graph coloring result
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
            guard !graph.hasRunOut else { return ColoringSummary(colorCount: 0, isProper: false) }
            observation?.receive(.orderingSelected)
            guard !graph.hasRunOut else { return ColoringSummary(colorCount: 0, isProper: false) }

            // Open the strategy separately so this also works on older runtimes
            // that cannot cast directly to a constrained protocol existential.
            func prepare<Order: IncidenceOrdering>(_ order: Order) -> ((MemoizedGraph<Graph>) -> [Graph.VertexDescriptor])? {
                order.orderForColoring(in:) as? (MemoizedGraph<Graph>) -> [Graph.VertexDescriptor]
            }
            if !(Graph.self is any StoredIncidences.Type),
                let ordering = orderingAlgorithm as? any IncidenceOrdering, ordering.readsIncidences,
                let order = prepare(ordering)
            {
                let rows = graph.memoized()
                return assign(in: rows, order: order(rows), storingIn: &colors, observation: observation)
            }
            return assign(in: graph, order: graph.orderedVertices(using: orderingAlgorithm), storingIn: &colors, observation: observation)
        }

        @inlinable
        func assign<Rows: BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            order: [Graph.VertexDescriptor],
            storingIn colors: inout some MutablePropertyMap<Graph.VertexDescriptor, Color?>,
            observation: AlgorithmObservation<Event>?
        ) -> ColoringSummary where Rows.VertexDescriptor == Graph.VertexDescriptor, Rows.EdgeDescriptor == Graph.EdgeDescriptor {
            // Incoming and outgoing rows of an undirected view can consume
            // the same inputs. Index outgoing incidences once, including when
            // a filter leaves only one direction of a conflict visible.
            let index =
                Rows.self is any UndirectedIncidenceGraph.Type
                ? graph.coloringIndex(over: order, observed: observation != nil)
                : nil
            let cancellation = GraphCancellation(Rows.self)
            return graph.greedyColor(
                in: order,
                storingIn: &colors,
                neighbors: { vertex in
                    observation?.receive(.vertexExamined(vertex))
                    if let index {
                        if let observation {
                            cancellation.forEach(index.edges[vertex, default: []]) { observation.receive(.edgeExamined($0)) }
                        }
                        return index.neighbors[vertex]?.elements ?? []
                    }
                    return graph.coloringNeighbors(of: vertex) { observation?.receive(.edgeExamined($0)) }
                },
                assigned: { observation?.receive(.colorAssigned(vertex: $0, color: $1)) }
            )
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension SequentialVertexColoringAlgorithm.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
