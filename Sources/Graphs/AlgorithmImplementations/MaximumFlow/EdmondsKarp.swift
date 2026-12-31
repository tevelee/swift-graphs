#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Edmonds-Karp algorithm for computing maximum flow.
    ///
    /// This algorithm finds the maximum flow in a flow network by using BFS to find
    /// shortest augmenting paths, which guarantees polynomial time complexity.
    ///
    /// - Complexity: O(V * E^2) where V is the number of vertices and E is the number of edges
    public struct EdmondsKarp<
        Graph: IncidenceGraph & VertexListGraph,
        Flow: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
        /// An event emitted synchronously while Edmonds-Karp advances.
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
            /// A vertex was assigned to a search level.
            case levelAssigned(LevelAssignment)
        }

        /// The capacity cost definition for edge capacities.
        @usableFromInline
        let capacityCost: CostDefinition<Graph, Flow>

        /// Creates a new Edmonds-Karp algorithm.
        ///
        /// - Parameter capacity: The capacity cost definition for edge capacities.
        @inlinable
        public init(capacity: CostDefinition<Graph, Flow>) {
            self.capacityCost = capacity
        }

        /// Computes the maximum flow using Edmonds-Karp algorithm.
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
                searchStarted: { observation?.receive(.pathSearchStarted(.init(source: source, sink: sink))) },
                discovered: { edge, residual, vertex, level in
                    guard let observation else { return }
                    observation.receive(.edgeExamined(.init(edge: edge, residualCapacity: residual)))
                    guard !graph.hasRunOut else { return }
                    observation.receive(.levelAssigned(.init(vertex: vertex, level: level)))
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

    extension EdmondsKarp.Event: EdgeExaminedEvent {
        @inlinable
        public static func examinedEdge(from event: Self) -> EdmondsKarp.EdgeExamination? {
            guard case .edgeExamined(let examination) = event else { return nil }
            return examination
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsKarp {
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

    /// Details about assigning a vertex to a search level.
    public struct LevelAssignment {
        /// The assigned vertex.
        public let vertex: Vertex
        /// The assigned level.
        public let level: Int

        /// Creates level-assignment details.
        @inlinable
        init(vertex: Vertex, level: Int) {
            self.vertex = vertex
            self.level = level
        }
    }

    /// Typed selectors for Edmonds-Karp events.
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
        /// Selects vertex level assignments.
        public static var levelAssigned: AlgorithmEventCase<Event, LevelAssignment> {
            .init {
                guard case .levelAssigned(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsKarp.EdgeExamination: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsKarp.PathAugmentation: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsKarp.FlowUpdate: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsKarp.PathSearch: Sendable where Graph.VertexDescriptor: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsKarp.LevelAssignment: Sendable where Graph.VertexDescriptor: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension EdmondsKarp.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Flow: Sendable {}
