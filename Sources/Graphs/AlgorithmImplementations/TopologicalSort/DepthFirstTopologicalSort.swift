#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// DFS-based algorithm for topological sorting.
    ///
    /// This algorithm uses depth-first search and processes vertices in reverse finish time order.
    /// If a back edge is detected during DFS, the graph contains a cycle.
    ///
    /// The sort reads each outgoing edge sequence once. The result retains the original
    /// vertex order and earliest generations for scheduling without another traversal.
    ///
    /// - Complexity: O(V + E) time and O(V + C) temporary space for C cross edges.
    ///   Observers also buffer outgoing edges on the active path.
    public struct DepthFirstTopologicalSort<Graph: IncidenceGraph & VertexListGraph>: TopologicalSortAlgorithm, Sendable
    where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while the depth-first topological sort runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The search reached a vertex for the first time.
            case vertexDiscovered(Vertex)
            /// An edge is about to be followed or skipped.
            case edgeExamined(Edge)
            /// An edge led to a new vertex.
            case treeEdgeTraversed(Edge)
            /// An edge led back to the active path, so it closes a cycle.
            case backEdgeDetected(Edge)
            /// An edge led to a finished vertex that the search reached through the current one.
            case forwardEdgeTraversed(Edge)
            /// An edge led to a finished vertex in another branch.
            case crossEdgeTraversed(Edge)
            /// Every outgoing edge of a vertex has been examined.
            case vertexFinished(Vertex)
            /// The vertices of a cycle, which rules out an order. This is the last event.
            case cycleDetected([Vertex])
        }

        /// Selects one kind of event, as in `.observing(.vertexDiscovered)`.
        public enum EventCases {
            /// Selects vertices as the search discovers them.
            public static var vertexDiscovered: AlgorithmEventCase<Event, Vertex> {
                .vertexDiscovered
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects edges that lead to new vertices.
            public static var treeEdgeTraversed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .treeEdgeTraversed(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects edges that close a cycle.
            public static var backEdgeDetected: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .backEdgeDetected(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects edges to finished descendants.
            public static var forwardEdgeTraversed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .forwardEdgeTraversed(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects edges to finished vertices in other branches.
            public static var crossEdgeTraversed: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .crossEdgeTraversed(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects vertices as the search leaves them.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
            /// Selects the cycle that rules out an order.
            public static var cycleDetected: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cycleDetected(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// Creates a new DFS topological sort algorithm.
        @inlinable
        public init() {}

        // A forward edge shortcuts a tree path and cannot delay a vertex.
        // Only a tree parent or a cross edge can raise the earliest generation.
        @usableFromInline struct Dependencies {
            @usableFromInline let discovery: Int
            @usableFromInline let parent: Int?
            @usableFromInline var crossCount = 0

            @inlinable init(discovery: Int, parent: Int?) {
                self.discovery = discovery
                self.parent = parent
            }
        }

        /// Performs topological sort using DFS.
        ///
        /// - Parameters:
        ///   - graph: The graph to sort topologically.
        ///   - observation: An optional observation of the algorithm progress.
        /// - Returns: The topological sort result.
        @inlinable
        public func topologicalSort(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> TopologicalSortResult<Graph.VertexDescriptor> {
            topologicalSort(in: graph, observation: observation, retaining: { _, _ in })
        }

        @inlinable
        func topologicalSort<Input: IncidenceGraph & VertexListGraph>(
            in graph: Input,
            observation: AlgorithmObservation<Event>?,
            retaining: (Vertex, Edge) -> Void
        ) -> TopologicalSortResult<Vertex> where Input.VertexDescriptor == Vertex, Input.EdgeDescriptor == Edge {
            let tracking = observation.map { downstream in
                AlgorithmObservation<DepthFirstSearch<Input>.Event> { event in
                    switch event {
                        case .vertexDiscovered(let vertex): downstream.receive(.vertexDiscovered(vertex))
                        case .edgeExamined(let edge): downstream.receive(.edgeExamined(edge))
                        case .treeEdgeTraversed(let edge): downstream.receive(.treeEdgeTraversed(edge))
                        case .backEdgeTraversed(let edge): downstream.receive(.backEdgeDetected(edge))
                        case .forwardEdgeTraversed(let edge): downstream.receive(.forwardEdgeTraversed(edge))
                        case .crossEdgeTraversed(let edge): downstream.receive(.crossEdgeTraversed(edge))
                        case .vertexFinished(let vertex): downstream.receive(.vertexFinished(vertex))
                        case .vertexExamined: break
                    }
                }
            }

            let cancellation = GraphCancellation(Input.self)
            var forest = DepthFirstSearchVisits<Input>.Forest(graph: graph, observation: tracking)
            var vertices: [Vertex] = []
            var order: [Vertex] = []
            var active: [Dependencies] = []
            var finished: [Dependencies] = []
            // Each active vertex owns a suffix while it is on top of the DFS
            // stack. Move that suffix into finish order before its parent resumes.
            var pendingTargets: [Int] = []
            var crossTargets: [Int] = []
            var cycle: [Vertex] = []
            var scanned = 0
            guard !cancellation.hasRunOut else { return TopologicalSortResult(sortedVertices: []) }
            let roots = graph.vertices()
            let count = roots.underestimatedCount
            forest.reserveVisitCapacity(count)
            order.reserveCapacity(count)
            vertices.reserveCapacity(count)
            finished.reserveCapacity(count)
            for root in roots {
                guard !cancellation.hasRunOut else { break }
                vertices.append(root)
                guard forest.startTree(at: root) else { continue }
                while !cancellation.hasRunOut,
                    let step = forest.advance(
                        onBackEdge: { start, path in
                            guard cycle.isEmpty else { return }
                            cycle.reserveCapacity(path.count - start)
                            cancellation.forEach(path[start...]) { cycle.append($0.vertex) }
                            if cancellation.hasRunOut { cycle = [] }
                        },
                        onCrossEdge: { time in
                            pendingTargets.append(Int(time))
                            active[active.count - 1].crossCount += 1
                        },
                        onIncidence: retaining,
                        until: { _ in
                            scanned += 1
                            return cancellation.hasRunOut
                        },
                        allowing: { _, _, _ in true }
                    )
                {
                    switch step {
                        case .discovered:
                            active.append(Dependencies(discovery: Int(forest.time), parent: active.last?.discovery))
                        case .finished(let vertex):
                            order.append(vertex)
                            let dependencies = active.removeLast()
                            if dependencies.crossCount > 0 {
                                crossTargets.append(contentsOf: pendingTargets.suffix(dependencies.crossCount))
                                pendingTargets.removeLast(dependencies.crossCount)
                            }
                            finished.append(dependencies)
                    }
                }
            }
            order.reverse()
            var result = TopologicalSortResult(sortedVertices: order, hasCycle: !cycle.isEmpty, cycleVertices: cycle)
            guard !cancellation.hasRunOut else { return result }
            guard cycle.isEmpty else {
                observation?.receive(.cycleDetected(cycle))
                return result
            }

            result.scannedIncidences = scanned
            // DFS finishes each vertex once, even if the root listing repeats it.
            let listing = vertices.count == order.count ? vertices : UniqueElements(vertices).elements
            result.generationPlan = generationPlan(
                for: listing,
                finished: finished,
                crossTargets: crossTargets,
                forest: forest,
                cancellation: cancellation
            )
            return result
        }

        @inlinable func generationPlan<Input: IncidenceGraph>(
            for vertices: [Vertex],
            finished: [Dependencies],
            crossTargets: [Int],
            forest: DepthFirstSearchVisits<Input>.Forest,
            cancellation: GraphCancellation
        ) -> TopologicalSortResult<Vertex>.GenerationPlan? where Input.VertexDescriptor == Vertex {
            // The DFS clock advances twice per vertex. Discovery times index a
            // dense table and let cross edges refer to an already finished subtree.
            var levels = [Int](repeating: 0, count: Int(forest.time) + 1)
            var end = crossTargets.count
            for vertex in finished.reversed() {
                guard !cancellation.hasRunOut else { return nil }
                let index = vertex.discovery
                if let parent = vertex.parent {
                    levels[index] = max(levels[index], levels[parent] + 1)
                }
                let start = end - vertex.crossCount
                for target in crossTargets[start ..< end] {
                    guard !cancellation.hasRunOut else { return nil }
                    levels[target] = max(levels[target], levels[index] + 1)
                }
                end = start
            }
            var generations: [Int] = []
            generations.reserveCapacity(vertices.count)
            for vertex in vertices {
                guard !cancellation.hasRunOut, case .finished(let time) = forest.visits[vertex] else { return nil }
                generations.append(levels[Int(time)])
            }
            return .levels(vertices: vertices, levels: generations)
        }
    }

    extension DepthFirstTopologicalSort.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension DepthFirstTopologicalSort: ScansTopologicalInput {}

    extension DepthFirstTopologicalSort.Event: VertexDiscoveredEvent, VertexFinishedEvent, EdgeExaminedEvent {
        /// Returns a finished vertex carried by the event.
        @inlinable
        public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexFinished(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexDiscovered(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif
