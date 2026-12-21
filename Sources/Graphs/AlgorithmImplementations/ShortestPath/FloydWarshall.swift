#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import OrderedCollections

    /// Floyd-Warshall algorithm for computing shortest paths between all pairs of vertices.
    ///
    /// The Floyd-Warshall algorithm is a dynamic programming algorithm that finds shortest paths
    /// between all pairs of vertices in a weighted graph. Negative edge weights are supported
    /// when the graph has no negative-weight cycle.
    ///
    /// Floating-point rows are checked against the original edges in travel order.
    /// A row affected by rounding is recomputed with Bellman-Ford.
    ///
    /// - Complexity: O(E + V³) time and O(V²) space. Each recomputed row adds
    ///   O(VA) time for A distinct ordered endpoint pairs.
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
            /// The updated distance, including any final correction for rounding.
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
                .vertexExamined
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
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

        @usableFromInline
        typealias Arc = AllPairsShortestPaths<Vertex, Edge, Weight>.CapturedArc

        // No single edge may improve the row, and every finite label must be
        // realized by a chain of tight predecessor edges rooted at the source.
        @inlinable
        func consistent(
            from source: Int,
            distances: [RelaxationDistance<Weight>?],
            last: [Int?],
            arcs: [Arc],
            cancellation: GraphCancellation
        ) -> Bool {
            guard distances[source] == .zero else { return false }
            for arc in arcs {
                guard !cancellation.hasRunOut else { return false }
                guard let start = distances[arc.source] else { continue }
                guard let end = distances[arc.destination], end <= start + RelaxationDistance(arc.edge.cost) else { return false }
            }

            // Mark each vertex once. Reaching this walk's own mark means a cycle.
            var marks = [Int?](repeating: nil, count: distances.count)
            marks[source] = source
            for j in distances.indices where distances[j] != nil && marks[j] == nil {
                var v = j
                while marks[v] == nil {
                    guard !cancellation.hasRunOut, let index = last[v] else { return false }
                    let arc = arcs[index]
                    guard let prefix = distances[arc.source], prefix + RelaxationDistance(arc.edge.cost) == distances[v] else { return false }
                    marks[v] = j
                    v = arc.source
                }
                if marks[v] == j { return false }
            }
            return true
        }

        @inlinable
        func row(
            from i: Int,
            vertices: [Vertex],
            distances: [RelaxationDistance<Weight>?],
            last: [Int?],
            arcs: [Arc],
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) -> AllPairsShortestPaths<Vertex, Edge, Weight>.Row? {
            guard !cancellation.hasRunOut else { return nil }
            var predecessors: [Vertex: Edge?] = [:]
            if !(Weight.self is any FloatingPoint.Type) || consistent(from: i, distances: distances, last: last, arcs: arcs, cancellation: cancellation) {
                var costs = [Vertex: Cost<Weight>](minimumCapacity: vertices.count)
                for j in vertices.indices {
                    guard !cancellation.hasRunOut else { return nil }
                    costs[vertices[j]] = distances[j]?.cost ?? .infinite
                    if let index = last[j] { predecessors[vertices[j]] = arcs[index].edge.original }
                }
                return cancellation.hasRunOut ? nil : (costs, predecessors)
            }

            return AllPairsShortestPaths<Vertex, Edge, Weight>.recomputedRow(
                from: i,
                vertices: vertices,
                along: arcs,
                cancellation: cancellation,
                emit: { j, cost in
                    if let observation, cost != (distances[j]?.cost ?? .infinite) {
                        observation.receive(.distanceUpdated(.init(source: vertices[i], destination: vertices[j], distance: cost)))
                    }
                }
            )
        }

        /// Computes shortest paths between all pairs of vertices.
        ///
        /// - Parameter observation: An optional observation of the algorithm's progress.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        public func shortestPathsForAllPairs(observation: AlgorithmObservation<Event>? = nil) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            let cancellation = GraphCancellation(Graph.self)
            let indices = graph.vertexIndex()
            let vertices = indices.descriptors.elements
            guard !cancellation.hasRunOut else { return .empty }
            // Combine whole subpaths before converting to the public distance type.
            // Either half can be out of range even when the final distance fits.
            typealias Distance = RelaxationDistance<Weight>
            let empty = [Distance?](repeating: nil, count: vertices.count)
            var distances = Array(repeating: empty, count: vertices.count)
            var last = Array(repeating: [Int?](repeating: nil, count: vertices.count), count: vertices.count)
            var arcs: [Arc] = []

            // Keep the first cheapest incidence for each ordered pair. The
            // matrix stores offsets so edge descriptors need no equality.
            func store(_ i: Int, _ j: Int, _ edge: Edge, _ cost: Weight) -> Int {
                let arc: Arc = (i, (edge, cost), j)
                if let index = last[i][j] {
                    arcs[index] = arc
                    return index
                }
                arcs.append(arc)
                return arcs.count - 1
            }

            func improve(_ i: Int, _ j: Int, _ candidate: Distance, via index: @autoclosure () -> Int?) {
                if let previous = distances[i][j], previous <= candidate { return }
                distances[i][j] = candidate
                let offset = index()
                last[i][j] = offset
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
                    guard !cancellation.hasRunOut else { return .empty }
                    guard let destination = graph.destination(of: edge), !cancellation.hasRunOut, let j = indices[destination] else { continue }
                    guard !cancellation.hasRunOut else { return .empty }
                    observation?.receive(.edgeExamined(edge))
                    guard !cancellation.hasRunOut else { return .empty }
                    let cost = edgeWeight.costToExplore(edge, graph)
                    guard !cancellation.hasRunOut else { return .empty }
                    improve(i, j, Distance(cost), via: store(i, j, edge, cost))
                }
            }

            // Observers and custom arithmetic can cancel synchronously. With only
            // built-in arithmetic, bound external cancellation latency to 64 columns.
            let simple = Weight.self == Double.self || Weight.self == Float.self || Weight.self == Int.self || Weight.self == UInt.self
            let pollMask = simple && observation == nil ? 63 : 0

            // Going through k cannot make a missing k → j suffix reachable.
            // Trim the empty ends once, keeping the diagonal and any gaps inside.
            func columns(in row: [Distance?], diagonal: Int) -> Range<Int>? {
                var first = row.startIndex
                var end = row.endIndex
                while first < diagonal, row[first] == nil {
                    if first & pollMask == pollMask, cancellation.hasRunOut { return nil }
                    first += 1
                }
                guard !cancellation.hasRunOut else { return nil }
                while end > diagonal + 1, row[end - 1] == nil {
                    if end & pollMask == pollMask, cancellation.hasRunOut { return nil }
                    end -= 1
                }
                return first ..< end
            }

            for (k, intermediate) in vertices.enumerated() {
                guard !cancellation.hasRunOut else { return .empty }
                observation?.receive(.vertexExamined(intermediate))
                guard !cancellation.hasRunOut, let destinations = columns(in: distances[k], diagonal: k) else { return .empty }
                for i in vertices.indices {
                    guard !cancellation.hasRunOut else { return .empty }
                    guard let prefix = distances[i][k] else { continue }
                    for j in destinations {
                        if j & pollMask == pollMask, cancellation.hasRunOut { return .empty }
                        guard let suffix = distances[k][j] else { continue }
                        improve(i, j, prefix + suffix, via: last[k][j])
                    }
                }
                guard !cancellation.hasRunOut else { return .empty }
                observation?.receive(.intermediateVertexCompleted(k))
            }

            return AllPairsShortestPaths(vertices: vertices, cancellation: cancellation) { i, _ in
                row(from: i, vertices: vertices, distances: distances[i], last: last[i], arcs: arcs, cancellation: cancellation, observation: observation)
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
