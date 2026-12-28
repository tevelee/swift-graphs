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
    public struct SequentialColoring<
        Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph,
        Color: IntegerBasedColor
    > where Graph.VertexDescriptor: Hashable {

        /// An event emitted while sequential vertex coloring advances.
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
            /// The configured vertex-ordering algorithm was selected.
            case orderingSelected
        }

        /// Typed selectors for sequential-coloring events.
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
            guard !graph.hasRunOut else { return ColoringSummary(colorCount: 0, isProper: false) }
            observation?.receive(.orderingSelected)
            guard !graph.hasRunOut else { return ColoringSummary(colorCount: 0, isProper: false) }

            // Open the strategy separately so this also works on older runtimes
            // that cannot cast directly to a constrained protocol existential.
            func prepare<Order: IncidenceOrdering>(_ order: Order) -> ((OrderingRows<Graph>) -> [Graph.VertexDescriptor])? {
                order.orderForColoring(in:) as? (OrderingRows<Graph>) -> [Graph.VertexDescriptor]
            }
            if !(Graph.self is any StoredIncidences.Type),
                let ordering = orderingAlgorithm as? any IncidenceOrdering, ordering.readsIncidences,
                let order = prepare(ordering)
            {
                let rows = OrderingRows(graph)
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
            // An ordering keeps repeated positions. Coloring uses the first position of each vertex.
            let cancellation = GraphCancellation(Rows.self)
            let order = cancellation.descriptorIndex(order).descriptors.elements
            // Incoming and outgoing rows of an undirected view can consume
            // the same inputs. Index outgoing incidences once, including when
            // a filter leaves only one direction of a conflict visible.
            let index =
                Rows.self is any UndirectedIncidenceGraph.Type
                ? graph.coloringIndex(over: order, observed: observation != nil)
                : nil
            return graph.greedyColor(
                in: order,
                storingIn: &colors,
                sameVertex: ==,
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

    extension SequentialColoring.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Color: Sendable {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension SequentialColoring.Event: VertexExaminedEvent, EdgeExaminedEvent, ColorAssignedEvent {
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
#endif
