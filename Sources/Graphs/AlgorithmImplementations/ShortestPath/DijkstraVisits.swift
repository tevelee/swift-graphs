#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// The visits of a ``Dijkstra`` search, nearest first. The search advances as you read them, and each distance is final.
    ///
    /// - Complexity: O((V + E) log V) for all visits, where V is the number of vertices and E is the number of edges
    public struct DijkstraVisits<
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
        public typealias Event = Dijkstra<Graph, EdgeWeight>.Event

        /// A settled vertex with its distance and the route that reached it.
        public struct Visit {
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
            init(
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

        /// A vertex waiting in the queue, with the cost of the route that put it there.
        @usableFromInline struct PriorityItem {
            /// The vertices of the searched graph.
            @usableFromInline typealias Vertex = Graph.VertexDescriptor
            /// The waiting vertex.
            @usableFromInline let vertex: Vertex
            /// The cost of the route to the vertex.
            @usableFromInline let cost: Cost<Weight>

            @inlinable
            init(vertex: Vertex, cost: Cost<Weight>) {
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

        /// Creates a search from the source.
        @inlinable
        public init(
            on graph: Graph,
            from source: Vertex,
            weight: CostDefinition<Graph, EdgeWeight>
        ) {
            self.graph = graph
            self.source = source
            self.configuration = .init(weight)
        }

        @inlinable
        public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
            Iterator(graph: graph, source: source, configuration: configuration, observation: observation)
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline var finished = false
            @usableFromInline
            var state: WeightedSearchState<Graph, EdgeWeight>
            @usableFromInline
            let observation: AlgorithmObservation<Event>?

            /// Starts a new search with independent queue and distance state.
            @inlinable
            init(
                graph: Graph,
                source: Vertex,
                edgeWeight: CostDefinition<Graph, EdgeWeight>,
                observation: AlgorithmObservation<Event>? = nil
            ) {
                self.init(graph: graph, source: source, configuration: .init(edgeWeight), observation: observation)
            }

            @inlinable
            init(
                graph: Graph,
                source: Vertex,
                configuration: WeightedSearchConfiguration<Graph, EdgeWeight>,
                observation: AlgorithmObservation<Event>? = nil
            ) {
                self.state = .init(graph: graph, source: source, configuration: configuration, initialDistance: .zero)
                self.observation = observation
            }

            @inlinable
            public mutating func next() -> Visit? {
                next(skippingSettledDestinations: false)
            }

            @inlinable
            mutating func next(skippingSettledDestinations: Bool) -> Visit? {
                guard !finished else { return nil }
                guard let vertex = state.next(skippingSettledDestinations: skippingSettledDestinations, observation: observation) else {
                    finished = true
                    return nil
                }
                return Visit(source: state.origins?[vertex] ?? state.source, currentVertex: vertex, labels: state.labels)
            }
        }
    }

    extension DijkstraVisits: Sequence {
        @inlinable
        public func makeIterator() -> Iterator {
            makeIterator(observation: nil)
        }
    }

    extension DijkstraVisits.PriorityItem: Sendable where Vertex: Sendable, EdgeWeight.Distance: Sendable {}

    extension DijkstraVisits.PriorityItem: Equatable {
        @inlinable
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.cost == rhs.cost
        }
    }

    extension DijkstraVisits.PriorityItem: Comparable {
        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }

    extension DijkstraVisits.Visit {
        /// The settled distance of the vertex that is being examined.
        @inlinable
        public func currentDistance() -> Weight {
            switch distance(to: currentVertex) {
                case .finite(let value):
                    return value
                case .infinite:
                    assertionFailure("The currently examined vertex should always be reachable")
                    return .zero
            }
        }

        @inlinable
        public func distance(to vertex: Vertex) -> Cost<Weight> {
            snapshot.distance(to: vertex, property: distanceProperty)
        }

        @inlinable
        public func predecessorEdge(of vertex: Vertex) -> Edge? {
            snapshot.predecessor(of: vertex, property: predecessorEdgeProperty)
        }

    }

    extension DijkstraVisits: AlgorithmObservationSequence {}

    extension DijkstraVisits.Visit: ShortestPathResult {}
#endif
