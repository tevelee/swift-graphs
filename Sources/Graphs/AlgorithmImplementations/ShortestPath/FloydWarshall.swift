#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Floyd-Warshall algorithm for computing shortest paths between all pairs of vertices.
    ///
    /// The Floyd-Warshall algorithm is a dynamic programming algorithm that finds shortest paths
    /// between all pairs of vertices in a weighted graph. Negative edge weights are supported
    /// when the graph has no negative-weight cycle.
    ///
    /// - Complexity: O(V³) where V is the number of vertices
    public struct FloydWarshall<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// A distance-table update reported by Floyd-Warshall.
        public struct DistanceUpdate {
            /// The path source.
            public let source: Vertex
            /// The path destination.
            public let destination: Vertex
            /// The improved distance.
            public let distance: Cost<Weight>

            /// Creates a distance-update payload.
            @inlinable
            public init(source: Vertex, destination: Vertex, distance: Cost<Weight>) {
                self.source = source
                self.destination = destination
                self.distance = distance
            }
        }

        /// An event emitted while Floyd-Warshall runs.
        public enum Event {
            /// A vertex was examined.
            case vertexExamined(Vertex)
            /// An edge was examined.
            case edgeExamined(Edge)
            /// A distance-table entry was updated.
            case distanceUpdated(DistanceUpdate)
            /// An intermediate-vertex iteration was completed.
            case intermediateVertexCompleted(Int)
        }

        /// Selectors for Floyd-Warshall events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects distance updates.
            public static var distanceUpdated: AlgorithmEventCase<Event, DistanceUpdate> {
                .init {
                    guard case .distanceUpdated(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects completed intermediate-vertex indices.
            public static var intermediateVertexCompleted: AlgorithmEventCase<Event, Int> {
                .init {
                    guard case .intermediateVertexCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// Creates a new Floyd-Warshall algorithm instance.
        ///
        /// - Parameters:
        ///   - graph: The graph to compute shortest paths for.
        ///   - edgeWeight: The cost definition for edge weights.
        @inlinable
        public init(
            on graph: Graph,
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.graph = graph
            self.edgeWeight = edgeWeight
        }

        /// Computes shortest paths between all pairs of vertices.
        ///
        /// - Parameter observation: An optional observation of the algorithm's progress.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        public func shortestPathsForAllPairs(observation: AlgorithmObservation<Event>? = nil) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            let cancellation = GraphCancellation(Graph.self)
            let vertices = Array(graph.vertices())
            guard !cancellation.hasRunOut else { return .empty }
            // Combine whole subpaths before converting to the public distance type.
            // Either half can be out of range even when the final distance fits.
            typealias Distance = RelaxationDistance<Weight>
            let indices = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            let empty = [Distance?](repeating: nil, count: vertices.count)
            var distances = Array(repeating: empty, count: vertices.count)
            var predecessors = Array(repeating: [Vertex: Edge?](), count: vertices.count)

            func improve(_ i: Int, _ j: Int, _ candidate: Distance, via edge: @autoclosure () -> Edge?) {
                if let previous = distances[i][j], previous <= candidate { return }
                distances[i][j] = candidate
                predecessors[i][vertices[j]] = edge()
                if candidate.wraps == 0, let observation, !cancellation.hasRunOut {
                    observation.receive(.distanceUpdated(.init(source: vertices[i], destination: vertices[j], distance: candidate.cost)))
                }
            }

            for (i, source) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return .empty }
                distances[i][i] = Distance(.zero)
                observation?.receive(.vertexExamined(source))
                guard !cancellation.hasRunOut else { return .empty }
                for edge in graph.outgoingEdges(of: source) {
                    guard let destination = graph.destination(of: edge), let j = indices[destination] else { continue }
                    guard !cancellation.hasRunOut else { return .empty }
                    observation?.receive(.edgeExamined(edge))
                    guard !cancellation.hasRunOut else { return .empty }
                    let cost = edgeWeight.costToExplore(edge, graph)
                    guard !cancellation.hasRunOut else { return .empty }
                    improve(i, j, Distance(cost), via: edge)
                }
            }

            for (k, intermediate) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return .empty }
                observation?.receive(.vertexExamined(intermediate))
                for i in vertices.indices {
                    guard !cancellation.hasRunOut else { return .empty }
                    guard let prefix = distances[i][k] else { continue }
                    // Each row polls once. An observed update also checks before calling the observer.
                    for j in vertices.indices {
                        guard let suffix = distances[k][j] else { continue }
                        improve(i, j, prefix + suffix, via: predecessors[k][vertices[j], default: nil])
                    }
                }
                guard !cancellation.hasRunOut else { return .empty }
                observation?.receive(.intermediateVertexCompleted(k))
            }

            return AllPairsShortestPaths(vertices: vertices) { i, _ in
                guard !cancellation.hasRunOut else { return nil }
                let costs = Dictionary(uniqueKeysWithValues: zip(vertices, distances[i].map { $0?.cost ?? .infinite }))
                return (costs, predecessors[i])
            }
        }
    }

    extension FloydWarshall: ShortestPathsForAllPairsAlgorithm {
        @inlinable
        public func shortestPathsForAllPairs(in graph: Graph, observation: AlgorithmObservation<Event>?) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            graph.shortestPathsForAllPairs(using: .floydWarshall(weight: edgeWeight), observation: observation)
        }
    }

    extension FloydWarshall: AlgorithmObserving {}

    extension FloydWarshall {
        /// Creates a new Floyd-Warshall algorithm instance.
        ///
        /// - Parameters:
        ///   - graph: The graph to compute shortest paths for.
        ///   - edgeWeight: The cost definition for edge weights.
        /// - Returns: A new Floyd-Warshall algorithm instance.
        @inlinable
        public static func create<G: IncidenceGraph & VertexListGraph, W: AdditiveArithmetic & Comparable>(
            on graph: G,
            edgeWeight: CostDefinition<G, W>
        ) -> FloydWarshall<G, W> where G.VertexDescriptor: Hashable {
            FloydWarshall<G, W>(on: graph, edgeWeight: edgeWeight)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension FloydWarshall.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
