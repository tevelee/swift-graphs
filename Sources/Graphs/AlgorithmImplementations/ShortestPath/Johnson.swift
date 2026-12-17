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

        /// Edge costs used for every query.
        public let weight: CostDefinition<Graph, Weight>

        /// Creates a new Johnson algorithm instance.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(
            weight: CostDefinition<Graph, Weight>
        ) {
            self.weight = weight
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

            // All rows share the same reduced costs. Preserve incidence order and
            // original edge descriptors so equal-cost routes keep the same predecessor.
            let indices = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            let offsets = vertices.map { potentials.distance(to: $0) ?? .zero }
            var outgoing = Array(repeating: [(edge: Edge, target: Int, cost: Distance)](), count: vertices.count)
            for (i, vertex) in vertices.enumerated() {
                if graph.hasRunOut { break }
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let end = graph.destination(of: edge), let j = indices[end] else { continue }
                    // Match the relaxation order to avoid negative rounding errors.
                    let reduced = offsets[i] + Distance(weight.costToExplore(edge, graph)) - offsets[j]
                    outgoing[i].append((edge, j, Nonnegative(reduced).distance))
                }
            }

            let unreachable = Dictionary(uniqueKeysWithValues: vertices.lazy.map { ($0, Cost<Weight>.infinite) })
            let cancellation = GraphCancellation(Graph.self)
            return AllPairsShortestPaths(vertices: vertices) { i, source in
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.dijkstraStarted(source))
                var distances = unreachable
                distances[source] = .finite(.zero)
                var predecessors: [Vertex: Edge?] = [:]
                var best = IndexedPropertyMap<Int, Distance?>(count: vertices.count, repeating: nil)
                var frontier = HeapFrontier<Int, Distance>()
                best[i] = .zero
                frontier.insert(i, at: .zero)
                // Keep reduced distances wide until the original cost is restored.
                // Strict improvements make stale heap entries safe to discard.
                while !cancellation.hasRunOut, let (u, distance) = frontier.next(in: best) {
                    if u != i {
                        distances[vertices[u]] = (distance - offsets[i] + offsets[u]).cost
                    }
                    for (edge, v, cost) in outgoing[u] {
                        let offer = distance + cost
                        if let previous = best[v], previous <= offer { continue }
                        best[v] = offer
                        predecessors[vertices[v]] = edge
                        frontier.insert(v, at: offer)
                    }
                }
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.dijkstraCompleted(source))
                guard !cancellation.hasRunOut else { return nil }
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
            let cycle = graph.relaxDistances(&potentials, along: edges, weight: { weight.costToExplore($0, graph) })
            return cycle == nil ? potentials : nil
        }
    }

    extension Johnson: ShortestPathsForAllPairsAlgorithm, ShortestPathAlgorithm {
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
