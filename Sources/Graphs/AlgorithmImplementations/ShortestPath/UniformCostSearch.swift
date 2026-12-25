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

        /// Uniform-cost search and Dijkstra publish the same event types.
        public typealias Event = Dijkstra<Graph, EdgeWeight>.Event
        /// Event selectors shared with Dijkstra.
        public typealias EventCases = Dijkstra<Graph, EdgeWeight>.EventCases
        /// A finalized visit, suitable for incremental path queries.
        public typealias Result = Dijkstra<Graph, EdgeWeight>.Result
        /// A vertex and its current cost.
        public typealias PriorityItem = Dijkstra<Graph, EdgeWeight>.PriorityItem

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
            Iterator(base: .init(graph: graph, source: source, configuration: configuration, observation: observation))
        }

        /// An iterator for uniform cost search.
        public struct Iterator: IteratorProtocol {
            @usableFromInline
            var base: Dijkstra<Graph, EdgeWeight>.Iterator

            @inlinable
            init(base: Dijkstra<Graph, EdgeWeight>.Iterator) {
                self.base = base
            }

            // A stale heap entry can remain even after every label has settled.
            @usableFromInline var exhausted: Bool { base.state.settled.count == base.state.labels.byVertex.count }

            /// Starts a new search with independent queue and distance state.
            @inlinable
            public init(
                graph: Graph,
                source: Vertex,
                edgeWeight: CostDefinition<Graph, EdgeWeight>,
                observation: AlgorithmObservation<Event>? = nil
            ) {
                base = .init(graph: graph, source: source, edgeWeight: edgeWeight, observation: observation)
            }

            @inlinable
            public mutating func next() -> Result? {
                base.next(skippingSettledDestinations: true)
            }
        }
    }

    extension UniformCostSearch: AlgorithmObservationSequence {
        @inlinable
        public func makeIterator() -> Iterator {
            makeIterator(observation: nil)
        }
    }

#endif
