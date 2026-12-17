#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Dinic's algorithm for computing maximum flow.
    ///
    /// This algorithm finds the maximum flow in a flow network by building level graphs
    /// and finding blocking flows, which provides better time complexity than Edmonds-Karp.
    ///
    /// - Complexity: O(V^2 * E) where V is the number of vertices and E is the number of edges
    public struct Dinic<
        Graph: IncidenceGraph & EdgeListGraph & VertexListGraph,
        Flow: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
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
            public init(edge: Edge, residualCapacity: Flow) {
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
            public init(edges: [Edge], flow: Flow) {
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
            public init(edge: Edge, flow: Flow) {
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
            public init(vertex: Vertex, level: Int) {
                self.vertex = vertex
                self.level = level
            }
        }

        /// An event emitted synchronously while Dinic's algorithm advances.
        public enum Event {
            /// A residual edge was examined.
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
            /// An edge became blocked.
            case edgeBlocked(Edge)
        }

        /// Typed selectors for Dinic events.
        public enum EventCases {
            /// Selects examined edges and their residual capacities.
            public static var edgeExamined: AlgorithmEventCase<Event, EdgeExamination> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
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
        ) -> MaxFlowResult<Vertex, Edge, Flow> {
            let (network, total) = solve(from: source, to: sink, in: graph, observation: observation)
            return network.result(in: graph, total: total)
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
            network.writeFlows(to: &flows)
            return total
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
            var total = Flow.zero
            while !cancellation.hasRunOut {
                observation?.receive(.levelGraphBuildStarted)
                var levels = Array(repeating: -1, count: network.vertices.count)
                var queue = [network.source]
                levels[network.source] = 0
                var head = 0
                while head < queue.count, !cancellation.hasRunOut {
                    let vertex = queue[head]
                    if vertex == network.sink { break }
                    for arc in network.outgoing[vertex] {
                        guard !cancellation.hasRunOut else { break }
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
                var current = Array(repeating: 0, count: levels.count)
                // Finds one path to the sink along increasing levels and fills it. Returns zero when none is left.
                func pushPath() -> Flow {
                    var path: [Int] = []
                    var vertex = network.source
                    while vertex != network.sink {
                        guard !cancellation.hasRunOut else { return .zero }
                        if current[vertex] < network.outgoing[vertex].count {
                            let arc = network.outgoing[vertex][current[vertex]]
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
                    guard let pushed = path.lazy.map({ network.capacity[$0] }).min() else { return .zero }
                    for arc in path.reversed() {
                        guard !cancellation.hasRunOut else { return .zero }
                        network.push(pushed, through: arc)
                        observation?.receive(.flowUpdated(.init(edge: network.originals[arc / 2], flow: pushed)))
                    }
                    return pushed
                }
                while !cancellation.hasRunOut {
                    let flow = pushPath()
                    if flow == .zero { break }
                    total += flow
                }
            }
            return (network, total)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension Dinic.Event: EdgeExaminedEvent {
        @inlinable
        public static func examinedEdge(from event: Self) -> Dinic.EdgeExamination? {
            guard case .edgeExamined(let examination) = event else { return nil }
            return examination
        }
    }
#endif
