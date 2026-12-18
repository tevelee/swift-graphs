#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Johnson's algorithm for computing shortest paths between all pairs of vertices.
    ///
    /// Johnson's algorithm is a method for finding shortest paths between all pairs of vertices
    /// in a sparse graph. It works by reweighting the graph to eliminate negative edges,
    /// then running Dijkstra's algorithm from each vertex.
    ///
    /// Each outgoing row and each incidence weight is read once. The stored edge descriptors
    /// retain their order when the same reduced costs are used for every source.
    ///
    /// - Complexity: O(V² + VE log(E + 1)) time and O(V² + E) space with a binary heap.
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
            /// A vertex is about to supply its outgoing row.
            case vertexExamined(Vertex)
            /// An incidence is about to supply its original weight.
            case edgeExamined(Edge)
            /// A reduced edge cost fits in `Weight`. Wider costs remain available to the search.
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

        @usableFromInline
        typealias Arc = (source: Int, edge: (original: Edge, cost: RelaxationDistance<Weight>), destination: Int)

        /// Replace each original cost in place and keep the offsets for restoring distances.
        @inlinable
        func reweight(
            _ arcs: inout [Arc],
            vertexCount: Int,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) -> [RelaxationDistance<Weight>]? {
            // A zero-cost edge from an implicit super-source makes every vertex reachable.
            var potentials = RelaxationLabels<Int, Weight>()
            for i in 0 ..< vertexCount { potentials.costs[i] = .finite(.zero) }
            let cycle = potentials.relax(cancellation: cancellation, vertexCount: vertexCount, along: arcs, weight: { $0.cost.value })
            guard !cancellation.hasRunOut else { return nil }
            guard cycle == nil else {
                observation?.receive(.negativeCycleDetected)
                return nil
            }
            let offsets = (0 ..< vertexCount).map { potentials.distance(to: $0) ?? .zero }
            for index in arcs.indices {
                if cancellation.hasRunOut { return nil }
                let arc = arcs[index]
                // Match the relaxation order to avoid negative rounding errors.
                let reduced = offsets[arc.source] + arc.edge.cost - offsets[arc.destination]
                arcs[index].edge.cost = Nonnegative(reduced).distance
                if let observation, case .finite(let value) = reduced.cost {
                    observation.receive(.edgeReweighted(.init(edge: arc.edge.original, weight: value)))
                }
            }
            return offsets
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
            let cancellation = GraphCancellation(Graph.self)
            let indices = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            // Capture each incidence once. The same row order breaks ties in every source search.
            var rows = [0]
            var arcs: [Arc] = []
            for (i, vertex) in vertices.enumerated() {
                if cancellation.hasRunOut { return .init(distances: [:], predecessors: [:]) }
                if let observation {
                    observation.receive(.vertexExamined(vertex))
                    guard !cancellation.hasRunOut else { return .init(distances: [:], predecessors: [:]) }
                }
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let end = graph.destination(of: edge), let j = indices[end] else { continue }
                    guard !cancellation.hasRunOut else { return .init(distances: [:], predecessors: [:]) }
                    if let observation {
                        observation.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { return .init(distances: [:], predecessors: [:]) }
                    }
                    arcs.append((i, (edge, Distance(weight.costToExplore(edge, graph))), j))
                }
                rows.append(arcs.count)
            }

            guard let offsets = reweight(&arcs, vertexCount: vertices.count, cancellation: cancellation, observation: observation) else {
                return .init(distances: [:], predecessors: [:])
            }
            let unreachable = Dictionary(uniqueKeysWithValues: vertices.lazy.map { ($0, Cost<Weight>.infinite) })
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
                    for (_, (edge, cost), v) in arcs[rows[u] ..< rows[u + 1]] {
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
