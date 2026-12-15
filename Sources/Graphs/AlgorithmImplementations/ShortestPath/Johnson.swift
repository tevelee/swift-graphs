#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Johnson's algorithm for computing shortest paths between all pairs of vertices.
    ///
    /// Johnson's algorithm is a method for finding shortest paths between all pairs of vertices
    /// in a sparse graph. It works by reweighting the graph to eliminate negative edges,
    /// then running Dijkstra's algorithm from each vertex.
    ///
    /// - Complexity: O(V² log V + VE) where V is the number of vertices and E is the number of edges
    public struct Johnson<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Weight: AdditiveArithmetic
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        public struct EdgeReweighting {
            public let edge: Edge
            public let weight: Weight

            @inlinable
            public init(edge: Edge, weight: Weight) {
                self.edge = edge
                self.weight = weight
            }
        }

        public enum Event {
            case vertexExamined(Vertex)
            case edgeExamined(Edge)
            case edgeReweighted(EdgeReweighting)
            case dijkstraStarted(Vertex)
            case dijkstraCompleted(Vertex)
            case negativeCycleDetected
        }

        public enum EventCases {
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeReweighted: AlgorithmEventCase<Event, EdgeReweighting> {
                .init {
                    guard case .edgeReweighted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var dijkstraStarted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .dijkstraStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var dijkstraCompleted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .dijkstraCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var negativeCycleDetected: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .negativeCycleDetected = $0 else { return nil }
                    return ()
                }
            }
        }

        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// Creates a new Johnson algorithm instance.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @_disfavoredOverload
        @inlinable
        public init(
            weight edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.edgeWeight = edgeWeight
        }

        /// Computes shortest paths between all pairs of vertices.
        ///
        /// - Parameters:
        ///   - graph: The graph to compute shortest paths for.
        ///   - observation: An optional observation of the algorithm's progress.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        public func shortestPathsForAllPairs(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            typealias Distance = RelaxationDistance<Weight>
            let vertices = Array(graph.vertices())
            guard let potentials = computeReweightingValues(for: vertices, in: graph) else {
                observation?.receive(.negativeCycleDetected)
                return AllPairsShortestPaths(distances: [:], predecessors: [:])
            }

            // Keep potentials and reduced distances in the same wider type until the
            // original distance is restored. Even a single reduced edge can exceed Weight.max.
            let weight = CostDefinition<Graph, Nonnegative<Distance>> { edge, graph in
                guard let from = graph.source(of: edge), let to = graph.destination(of: edge) else { return Nonnegative(.zero) }
                let cost = self.edgeWeight.costToExplore(edge, graph)
                // Add in the same order as the relaxation to avoid negative rounding errors.
                return Nonnegative((potentials.distance(to: from) ?? .zero) + Distance(cost) - (potentials.distance(to: to) ?? .zero))
            }

            let unreachable = Dictionary(uniqueKeysWithValues: vertices.lazy.map { ($0, Cost<Weight>.infinite) })
            return AllPairsShortestPaths(vertices: vertices) { _, source in
                guard !graph.hasRunOut else { return nil }
                var distances = unreachable
                distances[source] = .finite(.zero)
                var predecessors: [Vertex: Edge?] = [:]
                let sourcePotential = potentials.distance(to: source) ?? .zero
                observation?.receive(.dijkstraStarted(source))
                for result in Dijkstra(on: graph, from: source, edgeWeight: weight) {
                    let destination = result.currentVertex
                    guard destination != source, case .finite(let distance) = result.distance(of: destination) else { continue }
                    let adjusted = distance - sourcePotential + (potentials.distance(to: destination) ?? .zero)
                    distances[destination] = adjusted.cost
                    predecessors[destination] = result.predecessorEdge(of: destination)
                }
                observation?.receive(.dijkstraCompleted(source))
                return (distances, predecessors)
            }
        }

        /// A zero-cost edge from an implicit super-source makes every vertex reachable.
        @inlinable
        func computeReweightingValues(for vertices: [Vertex], in graph: Graph) -> RelaxationLabels<Vertex, Weight>? {
            var potentials = RelaxationLabels<Vertex, Weight>()
            for vertex in vertices { potentials.costs[vertex] = .finite(.zero) }
            let edges = vertices.flatMap { source in
                graph.outgoingEdges(of: source).compactMap { edge in graph.destination(of: edge).map { (source, edge, $0) } }
            }
            let cycle = graph.relaxDistances(&potentials, along: edges, weight: { edgeWeight.costToExplore($0, graph) })
            return cycle == nil ? potentials : nil
        }
    }

    extension Johnson: ShortestPathsForAllPairsAlgorithm {
        @inlinable
        public func shortestPathsForAllPairs(in graph: Graph) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            shortestPathsForAllPairs(in: graph, observation: nil)
        }
    }

    extension Johnson: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension Johnson.Event: VertexExaminedEvent, EdgeExaminedEvent {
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
