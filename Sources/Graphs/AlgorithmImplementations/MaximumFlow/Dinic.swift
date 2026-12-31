#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Dinic's algorithm for computing maximum flow.
    ///
    /// This algorithm finds the maximum flow in a flow network by building level graphs
    /// and finding blocking flows, which provides better time complexity than Edmonds-Karp.
    ///
    /// - Complexity: O(V^2 * E) where V is the number of vertices and E is the number of edges
    public struct Dinic<
        Graph: IncidenceGraph & VertexListGraph,
        Flow: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
        /// An event emitted synchronously while Dinic's algorithm advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A residual arc was examined while building the level graph.
            case edgeExamined(EdgeExamination)
            /// Flow augmentation along a path started.
            case pathAugmentationStarted(PathAugmentation)
            /// Flow was updated on an edge.
            case flowUpdated(FlowUpdate)
            /// Construction of a level graph started.
            case levelGraphBuildStarted
            /// A blocking-flow search started.
            case blockingFlowSearchStarted
            /// A vertex was assigned to a level graph layer.
            case levelAssigned(LevelAssignment)
            /// The preceding flow update exhausted the traversed residual arc.
            case edgeBlocked(Edge)
        }

        /// The capacity cost definition for edge capacities.
        @usableFromInline
        let capacityCost: CostDefinition<Graph, Flow>

        /// Creates a new Dinic's algorithm.
        ///
        /// - Parameter capacity: The capacity cost definition for edge capacities.
        @inlinable
        public init(capacity: CostDefinition<Graph, Flow>) {
            self.capacityCost = capacity
        }

        /// Computes the maximum flow using Dinic's algorithm.
        ///
        /// - Parameters:
        ///   - source: The source vertex
        ///   - sink: The sink vertex
        ///   - graph: The flow network graph
        ///   - observation: An optional observation to observe the algorithm progress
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
            let cancellation = network.cancellation
            var total = CompensatedSum<Flow>()
            while !cancellation.hasRunOut {
                observation?.receive(.levelGraphBuildStarted)
                var levels = Array(repeating: -1, count: network.vertices.count)
                var queue = [network.source]
                levels[network.source] = 0
                var head = 0
                while head < queue.count, !cancellation.hasRunOut {
                    let vertex = queue[head]
                    if vertex == network.sink { break }
                    for arc in network.outgoingArcs(of: vertex) {
                        guard !cancellation.hasRunOut else { break }
                        if let observation {
                            observation.receive(.edgeExamined(.init(edge: network.originals[arc / 2], residualCapacity: network.capacity[arc])))
                            guard !cancellation.hasRunOut else { break }
                        }
                        guard network.capacity[arc] > .zero else { continue }
                        let next = network.destination[arc]
                        guard levels[next] == -1 else { continue }
                        levels[next] = levels[vertex] + 1
                        queue.append(next)
                        observation?.receive(.levelAssigned(.init(vertex: network.vertices[next], level: levels[next])))
                    }
                    head += 1
                }
                guard !cancellation.hasRunOut, levels[network.sink] >= 0 else { break }
                observation?.receive(.blockingFlowSearchStarted)
                if network.source == network.sink { break }
                var current = network.offsets
                var path: [Int] = []
                // Finds one path to the sink along increasing levels and fills it. Returns zero when none is left.
                func pushPath() -> Flow {
                    path.removeAll(keepingCapacity: true)
                    var vertex = network.source
                    while vertex != network.sink {
                        guard !cancellation.hasRunOut else { return .zero }
                        if current[vertex] < network.offsets[vertex + 1] {
                            let arc = network.arcs[current[vertex]]
                            let next = network.destination[arc]
                            if network.capacity[arc] > .zero && levels[next] == levels[vertex] + 1 {
                                path.append(arc)
                                vertex = next
                            } else {
                                current[vertex] += 1
                            }
                        } else if let arc = path.popLast() {
                            // Nothing leads on from here, so the vertex before it tries its next arc.
                            vertex = network.destination[arc ^ 1]
                            current[vertex] += 1
                        } else {
                            return .zero
                        }
                    }
                    guard let pushed = path.lazy.map({ network.available($0) }).min() else { return .zero }
                    observation?.receive(.pathAugmentationStarted(.init(edges: path.map { network.originals[$0 / 2] }, flow: pushed)))
                    for arc in path.reversed() {
                        guard !cancellation.hasRunOut else { return .zero }
                        network.push(pushed, through: arc)
                        if let observation {
                            let edge = network.originals[arc / 2]
                            observation.receive(.flowUpdated(.init(edge: edge, flow: pushed)))
                            if !cancellation.hasRunOut && network.capacity[arc] == .zero {
                                observation.receive(.edgeBlocked(edge))
                            }
                        }
                    }
                    return pushed
                }
                while !cancellation.hasRunOut {
                    let flow = pushPath()
                    if flow == .zero { break }
                    total += flow
                }
            }
            return (network, total.rounded())
        }
    }

    extension Dinic.Event: EdgeExaminedEvent {
        @inlinable
        public static func examinedEdge(from event: Self) -> Dinic.EdgeExamination? {
            guard case .edgeExamined(let examination) = event else { return nil }
            return examination
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Dinic {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edge type of the graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// Details about an edge examination in the residual graph.
    public struct EdgeExamination {
        /// The original edge, even when examining its backward residual arc.
        public let edge: Edge
        /// The capacity of the examined residual arc, which can be zero.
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
        /// Original edge descriptors in source-to-sink order, including for backward arcs.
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
        /// The flow pushed through the edge.
        public let flow: Flow

        /// Creates flow-update details.
        @inlinable
        init(edge: Edge, flow: Flow) {
            self.edge = edge
            self.flow = flow
        }
    }

    /// Details about assigning a vertex to a level graph layer.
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

    /// Typed selectors for Dinic events.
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
        /// Selects level graph builds as they start.
        public static var levelGraphBuildStarted: AlgorithmEventCase<Event, Void> { .init { if case .levelGraphBuildStarted = $0 { () } else { nil } } }
        /// Selects blocking-flow searches as they start.
        public static var blockingFlowSearchStarted: AlgorithmEventCase<Event, Void> {
            .init { if case .blockingFlowSearchStarted = $0 { () } else { nil } }
        }
        /// Selects vertex level assignments.
        public static var levelAssigned: AlgorithmEventCase<Event, LevelAssignment> {
            .init {
                guard case .levelAssigned(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects blocked edges.
        public static var edgeBlocked: AlgorithmEventCase<Event, Edge> {
            .init {
                guard case .edgeBlocked(let value) = $0 else { return nil }
                return value
            }
        }
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Dinic.EdgeExamination: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Dinic.PathAugmentation: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Dinic.FlowUpdate: Sendable where Graph.EdgeDescriptor: Sendable, Flow: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Dinic.LevelAssignment: Sendable where Graph.VertexDescriptor: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension Dinic.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Flow: Sendable {}
