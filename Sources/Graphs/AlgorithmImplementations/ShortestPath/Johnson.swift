#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import OrderedCollections

    /// Johnson's algorithm for computing shortest paths between all pairs of vertices.
    ///
    /// Johnson's algorithm is a method for finding shortest paths between all pairs of vertices
    /// in a sparse graph. It works by reweighting the graph to eliminate negative edges,
    /// then running Dijkstra's algorithm from each vertex.
    ///
    /// Each outgoing row and each incidence weight is read once. The stored edge descriptors
    /// retain their order. Potentials order the queue, while original weights accumulate
    /// in travel order so rounding cannot erase the cost of a path.
    ///
    /// - Complexity: O(V² + VE log(E + 1)) time and O(V² + E) space with a binary heap.
    ///   Each source for which rounded priorities settle a vertex too early adds
    ///   O(VE) time for a Bellman-Ford pass over the captured graph.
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
                .vertexExamined
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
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

        /// The most cores to use, or nil for all of them.
        @usableFromInline var coreLimit: Int? = 1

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
        typealias Arc = AllPairsShortestPaths<Vertex, Edge, Weight>.CapturedArc

        /// Compute queue offsets and report the corresponding reduced edge costs.
        @inlinable
        func reweight(
            _ arcs: [Arc],
            vertexCount: Int,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) -> [RelaxationDistance<Weight>]? {
            // A zero-cost edge from an implicit super-source makes every vertex reachable.
            var potentials = RelaxationLabels<Int, Weight>()
            for i in 0 ..< vertexCount {
                guard !cancellation.hasRunOut else { return nil }
                potentials.costs[i] = .finite(.zero)
            }
            let cycle = potentials.relax(cancellation: cancellation, vertexCount: vertexCount, along: arcs, weight: { $0.cost })
            guard !cancellation.hasRunOut else { return nil }
            guard cycle == nil else {
                observation?.receive(.negativeCycleDetected)
                return nil
            }
            var offsets: [RelaxationDistance<Weight>] = []
            offsets.reserveCapacity(vertexCount)
            for i in 0 ..< vertexCount {
                guard !cancellation.hasRunOut else { return nil }
                offsets.append(potentials.distance(to: i) ?? .zero)
            }
            guard let observation else { return offsets }
            for arc in arcs {
                if cancellation.hasRunOut { return nil }
                // Match the relaxation order to avoid negative rounding errors.
                let candidate = offsets[arc.source] + RelaxationDistance(arc.edge.cost)
                guard !cancellation.hasRunOut else { return nil }
                let reduced = candidate - offsets[arc.destination]
                guard !cancellation.hasRunOut else { return nil }
                if case .finite(let value) = reduced.cost {
                    observation.receive(.edgeReweighted(.init(edge: arc.edge.original, weight: value)))
                }
            }
            return offsets
        }

        @inlinable
        func capture(
            _ graph: Graph,
            indices: DescriptorIndex<Vertex>,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) -> (rows: [Int], arcs: [Arc])? {
            // Capture each incidence once. The same row order breaks ties in every source search.
            var rows = [0]
            var arcs: [Arc] = []
            for (i, vertex) in indices.descriptors.enumerated() {
                if cancellation.hasRunOut { return nil }
                if let observation {
                    observation.receive(.vertexExamined(vertex))
                    guard !cancellation.hasRunOut else { return nil }
                }
                for edge in graph.outgoingEdges(of: vertex) {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let end = graph.destination(of: edge), !cancellation.hasRunOut, let j = indices[end] else { continue }
                    guard !cancellation.hasRunOut else { return nil }
                    if let observation {
                        observation.receive(.edgeExamined(edge))
                        guard !cancellation.hasRunOut else { return nil }
                    }
                    arcs.append((i, (edge, weight.costToExplore(edge, graph)), j))
                }
                rows.append(arcs.count)
            }
            return (rows, arcs)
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
            let indices = graph.vertexIndex()
            let vertices = indices.descriptors.elements
            let cancellation = GraphCancellation(Graph.self)
            guard let (rows, arcs) = capture(graph, indices: indices, cancellation: cancellation, observation: observation) else { return .empty }
            guard let offsets = reweight(arcs, vertexCount: vertices.count, cancellation: cancellation, observation: observation) else {
                return .init(distances: [:], predecessors: [:])
            }
            var unreachable = [Vertex: Cost<Weight>](minimumCapacity: vertices.count)
            for vertex in vertices {
                guard !cancellation.hasRunOut else { return .empty }
                unreachable[vertex] = .infinite
            }
            // Built-in arithmetic cannot cancel the task. Bound the work between
            // polls to 64 captured edges, even when none improves a distance.
            let simple = Weight.self == Double.self || Weight.self == Float.self || Weight.self == Int.self || Weight.self == UInt.self
            let pollMask = simple ? 63 : 0
            // Only entries in reached belong to this source. A first offer always
            // overwrites any incoming arc left by an earlier source.
            typealias Workspace = (incoming: [Int], reached: [Int])
            let workspace: Workspace = (Array(repeating: 0, count: vertices.count), [])

            func materialize(
                from source: Vertex,
                labels: IndexedPropertyMap<Int, Distance?>,
                incoming: [Int],
                reached: [Int]
            ) -> AllPairsShortestPaths<Vertex, Edge, Weight>.Row? {
                var distances = unreachable
                distances[source] = .finite(.zero)
                guard !cancellation.hasRunOut else { return nil }
                var predecessors = [Vertex: Edge?](minimumCapacity: reached.count)
                for v in reached {
                    guard !cancellation.hasRunOut, let distance = labels[v] else { return nil }
                    distances[vertices[v]] = distance.cost
                    guard !cancellation.hasRunOut else { return nil }
                    predecessors[vertices[v]] = arcs[incoming[v]].edge.original
                }
                return (distances, predecessors)
            }

            func row(from i: Int, reusing workspace: inout Workspace) -> AllPairsShortestPaths<Vertex, Edge, Weight>.Row? {
                let source = vertices[i]
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.dijkstraStarted(source))
                guard !cancellation.hasRunOut else { return nil }
                workspace.reached.removeAll(keepingCapacity: true)
                var best = IndexedPropertyMap<Int, Distance?>(count: vertices.count, repeating: nil)
                var frontier = HeapFrontier<Int, Distance>()
                best[i] = .zero
                frontier.insert(i, at: .zero)
                // The reduced path cost is d(u) + h(source) - h(u). Omit the
                // common source offset and never recover d(u) by subtraction.
                // Two distinct labels can round to the same priority, so always
                // expand the best original label when its vertex comes off the heap.
                var settled = Array(repeating: false, count: vertices.count)
                var needsRepair = false
                search: while !cancellation.hasRunOut, let (u, _) = frontier.pop() {
                    guard !settled[u], let distance = best[u] else { continue }
                    settled[u] = true
                    for index in rows[u] ..< rows[u + 1] {
                        if index & pollMask == pollMask, cancellation.hasRunOut { return nil }
                        let (_, (_, cost), v) = arcs[index]
                        let offer = distance + Distance(cost)
                        if !simple, cancellation.hasRunOut { return nil }
                        if let previous = best[v] {
                            if previous <= offer { continue }
                        } else {
                            workspace.reached.append(v)
                        }
                        if settled[v] {
                            needsRepair = true
                            break search
                        }
                        guard !cancellation.hasRunOut else { return nil }
                        best[v] = offer
                        workspace.incoming[v] = index
                        frontier.insert(v, at: offer - offsets[v])
                    }
                }
                guard !cancellation.hasRunOut else { return nil }
                let row =
                    needsRepair
                    ? AllPairsShortestPaths<Vertex, Edge, Weight>.recomputedRow(
                        from: i,
                        vertices: vertices,
                        along: arcs,
                        cancellation: cancellation,
                        negativeCycle: { observation?.receive(.negativeCycleDetected) }
                    )
                    : materialize(from: source, labels: best, incoming: workspace.incoming, reached: workspace.reached)
                guard let row, !cancellation.hasRunOut else { return nil }
                observation?.receive(.dijkstraCompleted(source))
                return cancellation.hasRunOut ? nil : row
            }

            // Events have to arrive one at a time and in source order.
            let cores = observation == nil ? coreCount(limit: coreLimit, vertexCount: vertices.count, edgeCount: arcs.count) : 1
            guard cores == 1 else {
                let team = CoreTeam(size: cores, cancellation: cancellation) { workspace }
                let rows = team.rows(for: 0 ..< vertices.count) { row(from: $1, reusing: &$0) }
                guard let rows else { return .empty }
                return AllPairsShortestPaths(vertices: vertices, cancellation: cancellation) { i, _ in rows[i] }
            }
            var reused = workspace
            return AllPairsShortestPaths(vertices: vertices, cancellation: cancellation) { i, _ in row(from: i, reusing: &reused) }
        }
    }

    extension Johnson: ShortestPathsForAllPairsAlgorithm, ShortestPathAlgorithm {
        @inlinable
        public func shortestPathsForAllPairs(in graph: Graph) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            shortestPathsForAllPairs(in: graph, observation: nil)
        }
    }

    extension Johnson: AlgorithmObserving {}

    // Other cores hash the vertices, copy the edges and add the weights.
    extension Johnson where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Weight: Sendable {
        /// Searches from several vertices at the same time, each on its own core. The table stays exactly the same.
        ///
        /// ```swift
        /// let table = roads.shortestPathsForAllPairs(using: .johnson(weight: .property(\.minutes)).multicore())
        /// ```
        ///
        /// The call still returns when the whole table is ready. It reads the graph and its weights on the calling thread
        /// before the searches start. An observed run uses one core, so that its events arrive in order.
        ///
        /// - Parameter limit: The most cores to use at once. Leave it out to use every core.
        /// - Returns: The same strategy, running on several cores.
        /// - Precondition: `limit` is at least one.
        public func multicore(limit: Int? = nil) -> Self {
            precondition(limit.map { $0 > 0 } ?? true, "A search needs at least one core.")
            var copy = self
            copy.coreLimit = limit
            return copy
        }
    }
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
