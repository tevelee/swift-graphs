#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Ford-Fulkerson algorithm for computing maximum flow.
    ///
    /// The default breadth-first search uses the same shortest augmenting paths as Edmonds–Karp.
    /// For integral capacities, `augmentingPaths(using: .dfs())` lets the search follow one branch at a time.
    ///
    /// - Complexity: Each search takes O(V + E) time and space. Breadth-first search needs at most
    ///   O(V × E) augmentations. Depth-first search needs at most F augmentations for a maximum
    ///   flow of F units. Both policies finish with one unsuccessful search.
    public struct FordFulkerson<
        Graph: IncidenceGraph & VertexListGraph,
        Flow: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
        /// An event emitted synchronously while Ford-Fulkerson advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A residual edge was examined.
            case edgeExamined(EdgeExamination)
            /// Flow augmentation along a path started.
            case pathAugmentationStarted(PathAugmentation)
            /// Flow was updated on an edge.
            case flowUpdated(FlowUpdate)
            /// An augmenting-path search started.
            case pathSearchStarted(PathSearch)
        }

        /// How to find a path through arcs with positive residual capacity.
        public struct AugmentingPathSearch {
            @usableFromInline let depthFirst: Bool

            @inlinable
            init(depthFirst: Bool) {
                self.depthFirst = depthFirst
            }

            /// Uses a shortest augmenting path in number of arcs, as in Edmonds–Karp.
            @inlinable
            public static func bfs() -> Self { .init(depthFirst: false) }

            /// The same strategy as `bfs()`, spelled out.
            @inlinable
            public static func breadthFirst() -> Self { .init(depthFirst: false) }

            /// Follows one branch to completion before trying its siblings.
            /// Integral capacities ensure every augmentation increases the flow by at least one.
            @inlinable
            public static func dfs() -> Self where Flow: BinaryInteger { .init(depthFirst: true) }

            /// The same strategy as `dfs()`, spelled out.
            @inlinable
            public static func depthFirst() -> Self where Flow: BinaryInteger { .init(depthFirst: true) }
        }

        @usableFromInline var depthFirst = false

        /// Selects the residual path search. Breadth-first search is the default.
        @inlinable
        public func augmentingPaths(using search: AugmentingPathSearch) -> Self {
            var copy = self
            copy.depthFirst = search.depthFirst
            return copy
        }

        /// The capacity cost definition for edge capacities.
        @usableFromInline
        let capacityCost: CostDefinition<Graph, Flow>

        /// Creates a new Ford-Fulkerson algorithm.
        ///
        /// - Parameter capacity: The capacity cost definition for edge capacities.
        @inlinable
        public init(capacity: CostDefinition<Graph, Flow>) {
            self.capacityCost = capacity
        }

        /// Computes the maximum flow using Ford-Fulkerson algorithm.
        ///
        /// - Parameters:
        ///   - source: The source vertex
        ///   - sink: The sink vertex
        ///   - graph: The flow network graph
        ///   - observation: An optional algorithm observation
        /// - Returns: The maximum flow result
        @inlinable
        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MaximumFlowResult<Vertex, Edge, Flow> {
            let (network, total) = solve(from: source, to: sink, in: graph, observation: observation)
            return network.result(total: total)
        }

        /// Writes the final edge flows without constructing a minimum cut.
        @inlinable
        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            storingEdgeFlowsIn flows: inout some MutablePropertyMap<Edge, Flow>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Flow {
            let (network, total) = solve(from: source, to: sink, in: graph, observation: observation)
            return network.writeFlows(total: total, to: &flows)
        }

        @inlinable
        func solve(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> (ResidualNetwork<Vertex, Edge, Flow>, Flow) {
            var network = ResidualNetwork(graph: graph, source: source, sink: sink, capacityCost: capacityCost)
            let total = network.maximumFlow(
                depthFirst: depthFirst,
                searchStarted: { observation?.receive(.pathSearchStarted(.init(source: source, sink: sink))) },
                discovered: { edge, residual, _, _ in
                    observation?.receive(.edgeExamined(.init(edge: edge, residualCapacity: residual)))
                },
                pathFound: observation.map { observer in
                    { edges, flow in observer.receive(.pathAugmentationStarted(.init(edges: edges, flow: flow))) }
                },
                updated: observation.map { observer in
                    { edge, flow in observer.receive(.flowUpdated(.init(edge: edge, flow: flow))) }
                }
            )
            return (network, total)
        }
    }

    extension FordFulkerson.Event: EdgeExaminedEvent {
        @inlinable
        public static func examinedEdge(from event: Self) -> FordFulkerson.EdgeExamination? {
            guard case .edgeExamined(let examination) = event else { return nil }
            return examination
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension FordFulkerson {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// Details about an edge examination in the residual graph.
    public struct EdgeExamination {
        /// The edge being examined.
        public let edge: Edge
        /// The edge's residual capacity at examination time.
        public let residualCapacity: Flow

        /// Creates edge-examination details.
        @inlinable
        init(edge: Edge, residualCapacity: Flow) {
            self.edge = edge
            self.residualCapacity = residualCapacity
        }
    }

    /// Details about an augmenting path before flow is pushed through it.
    public struct PathAugmentation {
        /// The edges in the augmenting path.
        public let edges: [Edge]
        /// The flow to push through the path.
        public let flow: Flow

        /// Creates path-augmentation details.
        @inlinable
        init(edges: [Edge], flow: Flow) {
            self.edges = edges
            self.flow = flow
        }
    }

    /// Details about an edge flow update.
    public struct FlowUpdate {
        /// The updated edge.
        public let edge: Edge
        /// The new total flow for this descriptor across all its occurrences.
        public let flow: Flow

        /// Creates flow-update details.
        @inlinable
        init(edge: Edge, flow: Flow) {
            self.edge = edge
            self.flow = flow
        }
    }

    /// Details about an augmenting-path search.
    public struct PathSearch {
        /// The search source.
        public let source: Vertex
        /// The search sink.
        public let sink: Vertex

        /// Creates path-search details.
        @inlinable
        init(source: Vertex, sink: Vertex) {
            self.source = source
            self.sink = sink
        }
    }

    /// Typed selectors for Ford-Fulkerson events.
    public enum EventCases {
        /// Selects examined edges and their residual capacities.
        public static var edgeExamined: AlgorithmEventCase<Event, EdgeExamination> {
            .edgeExamined
        }
        /// Selects path augmentations as they start.
        public static var pathAugmentationStarted: AlgorithmEventCase<Event, PathAugmentation> {
            .init {
                guard case .pathAugmentationStarted(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects edge flow updates.
        public static var flowUpdated: AlgorithmEventCase<Event, FlowUpdate> {
            .init {
                guard case .flowUpdated(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects augmenting-path searches as they start.
        public static var pathSearchStarted: AlgorithmEventCase<Event, PathSearch> {
            .init {
                guard case .pathSearchStarted(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension FordFulkerson.EdgeExamination: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension FordFulkerson.PathAugmentation: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension FordFulkerson.FlowUpdate: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension FordFulkerson.PathSearch: Sendable where Graph.VertexDescriptor: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension FordFulkerson.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Flow: Sendable {}
