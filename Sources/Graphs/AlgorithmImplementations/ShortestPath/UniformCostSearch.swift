#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Uniform Cost Search algorithm for finding shortest paths from a source vertex.
    ///
    /// Uniform Cost Search is a search algorithm that explores vertices in order of their
    /// cost from the source. It guarantees finding the shortest path in weighted graphs.
    ///
    /// - Complexity: O(E + V log V) where E is the number of edges and V is the number of vertices
    public struct UniformCostSearch<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Details about a successful edge relaxation.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while uniform-cost search runs.
        public enum Event {
            /// A vertex was removed from the priority queue for examination.
            case vertexExamined(Vertex)
            /// An outgoing edge was examined.
            case edgeExamined(Edge)
            /// An edge improved its destination's distance.
            case edgeRelaxed(Relaxation)
            /// An edge did not improve its destination's distance.
            case edgeNotRelaxed(Edge)
            /// A vertex and all of its outgoing edges were finished.
            case vertexFinished(Vertex)
        }

        /// Selectors for uniform-cost search events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let vertex) = $0 else { return nil }
                    return vertex
                }
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let edge) = $0 else { return nil }
                    return edge
                }
            }
            /// Selects successful edge relaxations.
            public static var edgeRelaxed: AlgorithmEventCase<Event, Relaxation> {
                .init {
                    guard case .edgeRelaxed(let relaxation) = $0 else { return nil }
                    return relaxation
                }
            }
            /// Selects edges that were not relaxed.
            public static var edgeNotRelaxed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeNotRelaxed(let edge) = $0 else { return nil }
                    return edge
                }
            }
            /// Selects finished vertices.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexFinished(let vertex) = $0 else { return nil }
                    return vertex
                }
            }
        }

        /// The result of a uniform cost search iteration.
        public struct Result {
            /// The vertex type of the graph.
            public typealias Vertex = Graph.VertexDescriptor
            /// The edge type of the graph.
            public typealias Edge = Graph.EdgeDescriptor
            /// The type in which weights add up to the distance of a route.
            public typealias Weight = EdgeWeight.Distance
            /// The source vertex from which shortest paths were computed.
            public let source: Vertex
            /// The current vertex being examined.
            public let currentVertex: Vertex
            /// The distance property type.
            public let distanceProperty: any VertexProperty<Cost<Weight>>.Type
            /// The predecessor edge property type.
            public let predecessorEdgeProperty: any VertexProperty<Edge?>.Type
            /// The property map containing distances and predecessors.
            @usableFromInline
            let snapshot: WeightedSearchSnapshot<Vertex, Edge, Weight>
            public var propertyMap: any PropertyMap<Vertex, VertexPropertyValues> { snapshot.propertyMap }

            @inlinable
            init(source: Vertex, currentVertex: Vertex, labels: WeightedSearchLabels<Vertex, Edge, Weight>) {
                self.source = source
                self.currentVertex = currentVertex
                self.distanceProperty = DistanceProperty<Weight>.self
                self.predecessorEdgeProperty = PredecessorEdgeProperty<Edge>.self
                self.snapshot = .labels(labels)
            }

            /// Creates a new result.
            @inlinable
            public init(
                source: Vertex,
                currentVertex: Vertex,
                distanceProperty: any VertexProperty<Cost<Weight>>.Type,
                predecessorEdgeProperty: any VertexProperty<Edge?>.Type,
                propertyMap: any PropertyMap<Vertex, VertexPropertyValues>
            ) {
                self.source = source
                self.currentVertex = currentVertex
                self.distanceProperty = distanceProperty
                self.predecessorEdgeProperty = predecessorEdgeProperty
                self.snapshot = .properties(propertyMap)
            }
        }

        /// A priority queue item for uniform cost search.
        public struct PriorityItem {
            /// The vertex type of the graph.
            public typealias Vertex = Graph.VertexDescriptor
            /// The vertex.
            public let vertex: Vertex
            /// The cost to reach this vertex.
            public let cost: Cost<Weight>

            /// Creates a new priority item.
            @inlinable
            public init(vertex: Vertex, cost: Cost<Weight>) {
                self.vertex = vertex
                self.cost = cost
            }
        }

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let source: Vertex
        @usableFromInline
        var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>

        /// Creates a new uniform cost search algorithm instance.
        ///
        /// - Parameters:
        ///   - graph: The graph to search in.
        ///   - source: The source vertex.
        ///   - edgeWeight: The cost definition for edge weights.
        @inlinable
        public init(
            on graph: Graph,
            from source: Vertex,
            edgeWeight: CostDefinition<Graph, EdgeWeight>
        ) {
            self.graph = graph
            self.source = source
            self.configuration = .init(edgeWeight)
        }

        /// Creates an iterator for the uniform cost search.
        ///
        /// - Parameter observation: An optional observation of the algorithm's progress.
        /// - Returns: An iterator for the search.
        @inlinable
        public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
            var iterator = Iterator(
                graph: graph,
                source: source,
                edgeWeight: configuration.weight,
                observation: observation
            )
            iterator.state.configuration = configuration
            return iterator
        }

        /// An iterator for uniform cost search.
        public struct Iterator: IteratorProtocol {
            @usableFromInline
            var state: WeightedSearchState<Graph, EdgeWeight>
            @usableFromInline
            let observation: AlgorithmObservation<Event>?

            /// Starts a new search with independent queue and distance state.
            @inlinable
            public init(
                graph: Graph,
                source: Vertex,
                edgeWeight: CostDefinition<Graph, EdgeWeight>,
                observation: AlgorithmObservation<Event>? = nil
            ) {
                self.state = .init(graph: graph, source: source, weight: edgeWeight)
                self.observation = observation
            }

            @inlinable
            public mutating func next() -> Result? {
                guard let vertex = state.next(skippingSettledDestinations: true, observation: observation) else { return nil }
                return Result(source: state.source, currentVertex: vertex, labels: state.labels)
            }
        }
    }

    extension UniformCostSearch.Event: WeightedSearchEvent {}

    extension UniformCostSearch: Sequence {
        @inlinable
        public func makeIterator() -> Iterator {
            makeIterator(observation: nil)
        }
    }

    extension UniformCostSearch.PriorityItem: Equatable {
        @inlinable
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.cost == rhs.cost
        }
    }

    extension UniformCostSearch.PriorityItem: Comparable {
        @inlinable
        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }

    extension UniformCostSearch.Result {
        /// Gets the current distance.
        ///
        /// - Returns: The current distance.
        @inlinable
        public func currentDistance() -> Weight {
            switch distance(of: currentVertex) {
                case .finite(let value):
                    return value
                case .infinite:
                    assertionFailure("The currently examined vertex should always be reachable")
                    return .zero
            }
        }

        /// Gets the predecessor vertex.
        ///
        /// - Parameter graph: The graph.
        /// - Returns: The predecessor vertex.
        @inlinable
        public func predecessor(in graph: some IncidenceGraph<Vertex, Edge>) -> Vertex {
            predecessor(of: currentVertex, in: graph).unwrap(
                orReport: "The currently examined vertex should always have a predecessor"
            )
        }

        /// Gets the predecessor edge.
        ///
        /// - Returns: The predecessor edge.
        @inlinable
        public func predecessorEdge() -> Edge {
            predecessorEdge(of: currentVertex).unwrap(
                orReport: "The currently examined vertex should always have a predecessor edge"
            )
        }

        /// Gets the vertices in the current path.
        ///
        /// - Parameter graph: The graph.
        /// - Returns: The vertices in the current path.
        @inlinable
        public func vertices(in graph: some IncidenceGraph<Vertex, Edge>) -> [Vertex] {
            vertices(to: currentVertex, in: graph)
        }

        /// Gets the edges in the current path.
        ///
        /// - Parameter graph: The graph.
        /// - Returns: The edges in the current path.
        @inlinable
        public func edges(in graph: some IncidenceGraph<Vertex, Edge>) -> [Edge] {
            edges(to: currentVertex, in: graph)
        }

        /// Gets the current path.
        ///
        /// - Parameter graph: The graph.
        /// - Returns: The current path.
        @inlinable
        public func path(in graph: some IncidenceGraph<Vertex, Edge>) -> [(vertex: Vertex, edge: Edge)] {
            path(to: currentVertex, in: graph)
        }

        /// Gets the distance to a vertex.
        ///
        /// - Parameter vertex: The vertex.
        /// - Returns: The distance to the vertex.
        @inlinable
        public func distance(of vertex: Vertex) -> Cost<Weight> {
            snapshot.distance(to: vertex, property: distanceProperty)
        }

        /// Gets the predecessor edge of a vertex.
        ///
        /// - Parameter vertex: The vertex.
        /// - Returns: The predecessor edge, if one exists.
        @inlinable
        public func predecessorEdge(of vertex: Vertex) -> Edge? {
            snapshot.predecessor(of: vertex, property: predecessorEdgeProperty)
        }

    }

    extension UniformCostSearch: AlgorithmObservationSequence {}

    extension UniformCostSearch.Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent {
        /// Returns the examined vertex carried by the event.
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        /// Returns the examined edge carried by the event.
        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }

        /// Returns successful edge-relaxation details carried by the event.
        @inlinable
        public static func relaxation(from event: Self) -> UniformCostSearch.Relaxation? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }

    extension UniformCostSearch.Result: ShortestPathResult {}

    extension UniformCostSearch.PriorityItem: Sendable where Vertex: Sendable, EdgeWeight.Distance: Sendable {}
#endif
