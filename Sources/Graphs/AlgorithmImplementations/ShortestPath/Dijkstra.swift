#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Dijkstra's algorithm for finding shortest paths from a source vertex.
    /// For fixed-width integer distances, routes whose cost exceeds the maximum value are skipped.
    ///
    /// Dijkstra's algorithm is a greedy algorithm that finds the shortest paths from a source
    /// vertex to all other vertices in a weighted graph with non-negative edge weights.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct Dijkstra<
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
        /// Details about an edge that improved its destination's distance.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while Dijkstra's algorithm runs.
        public typealias Event = DijkstraSearch<Graph, EdgeWeight>.Event

        /// Selectors for Dijkstra events.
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

        /// The result of Dijkstra's algorithm execution.
        public struct Result {
            /// The vertex type of the graph.
            public typealias Vertex = Graph.VertexDescriptor
            /// The edge type of the graph.
            public typealias Edge = Graph.EdgeDescriptor
            /// The type in which weights add up to the distance of a route.
            public typealias Weight = EdgeWeight.Distance
            /// The source vertex from which shortest paths were computed.
            public let source: Vertex
            /// The current vertex being processed.
            public let currentVertex: Vertex
            /// The distance property type for storing shortest distances.
            public let distanceProperty: any VertexProperty<Cost<Weight>>.Type
            /// The predecessor edge property type for storing path information.
            public let predecessorEdgeProperty: any VertexProperty<Edge?>.Type
            @usableFromInline
            let snapshot: WeightedSearchSnapshot<Vertex, Edge, Weight>

            /// A snapshot of the distance and predecessor properties for this visit.
            @inlinable public var propertyMap: any PropertyMap<Vertex, VertexPropertyValues> { snapshot.propertyMap }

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

        public struct PriorityItem {
            public typealias Vertex = Graph.VertexDescriptor
            public let vertex: Vertex
            public let cost: Cost<Weight>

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
                self.init(graph: graph, source: source, edgeWeight: edgeWeight, initialDistance: .zero, observation: observation)
            }

            /// Continues a weighted path from a spur with the prefix cost already accumulated.
            @inlinable
            init(
                graph: Graph,
                source: Vertex,
                edgeWeight: CostDefinition<Graph, EdgeWeight>,
                initialDistance: Weight,
                observation: AlgorithmObservation<Event>? = nil
            ) {
                self.state = .init(graph: graph, source: source, weight: edgeWeight, initialDistance: initialDistance)
                self.observation = observation
            }

            @inlinable
            public mutating func next() -> Result? {
                next(skippingSettledDestinations: false)
            }

            @inlinable
            mutating func next(skippingSettledDestinations: Bool) -> Result? {
                guard let vertex = state.next(skippingSettledDestinations: skippingSettledDestinations, observation: observation) else { return nil }
                return Result(source: state.origins?[vertex] ?? state.source, currentVertex: vertex, labels: state.labels)
            }
        }
    }

    extension Dijkstra: Sequence {
        @inlinable
        public func makeIterator() -> Iterator {
            makeIterator(observation: nil)
        }
    }

    extension Dijkstra.PriorityItem: Sendable where Vertex: Sendable, EdgeWeight.Distance: Sendable {}

    extension Dijkstra.PriorityItem: Equatable {
        @inlinable
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.cost == rhs.cost
        }
    }

    extension Dijkstra.PriorityItem: Comparable {
        @inlinable
        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }

    extension Dijkstra.Result {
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

        @inlinable
        public func predecessor(in graph: some IncidenceGraph<Vertex, Edge>) -> Vertex {
            predecessor(of: currentVertex, in: graph).unwrap(
                orReport: "The currently examined vertex should always have a predecessor"
            )
        }

        @inlinable
        public func predecessorEdge() -> Edge {
            predecessorEdge(of: currentVertex).unwrap(
                orReport: "The currently examined vertex should always have a predecessor edge"
            )
        }

        @inlinable
        public func vertices(in graph: some IncidenceGraph<Vertex, Edge>) -> [Vertex] {
            vertices(to: currentVertex, in: graph)
        }

        @inlinable
        public func edges(in graph: some IncidenceGraph<Vertex, Edge>) -> [Edge] {
            edges(to: currentVertex, in: graph)
        }

        @inlinable
        public func path(in graph: some IncidenceGraph<Vertex, Edge>) -> [(vertex: Vertex, edge: Edge)] {
            path(to: currentVertex, in: graph)
        }

        @inlinable
        public func distance(of vertex: Vertex) -> Cost<Weight> {
            snapshot.distance(to: vertex, property: distanceProperty)
        }

        @inlinable
        public func predecessorEdge(of vertex: Vertex) -> Edge? {
            snapshot.predecessor(of: vertex, property: predecessorEdgeProperty)
        }

    }

    extension Dijkstra: AlgorithmObservationSequence {}

    extension Dijkstra.Result: ShortestPathResult {}
#endif
