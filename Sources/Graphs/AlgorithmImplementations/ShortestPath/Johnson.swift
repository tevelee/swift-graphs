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

        /// An edge and its cost after reweighting.
        public struct EdgeReweighting {
            /// The edge.
            public let edge: Edge
            /// The nonnegative cost that the searches use.
            public let weight: Weight

            @inlinable
            init(edge: Edge, weight: Weight) {
                self.edge = edge
                self.weight = weight
            }
        }

        /// An event emitted while Johnson’s algorithm runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex is about to supply its outgoing row.
            case vertexExamined(Vertex)
            /// An incidence is about to supply its original weight.
            case edgeExamined(Edge)
            /// A reduced edge cost fits in `Weight`. Wider costs remain available to the search.
            case edgeReweighted(EdgeReweighting)
            /// The search from one source is about to start.
            case dijkstraStarted(Vertex)
            /// The distances from one source are final.
            case dijkstraCompleted(Vertex)
            /// The graph has a cycle with a negative cost, so there are no shortest paths. This is the last event.
            case negativeCycleDetected
        }

        /// Selects one kind of event for `.observing`, such as `EventCases.dijkstraStarted`.
        public enum EventCases {
            /// Selects vertices as they supply their outgoing edges.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .vertexExamined
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects edges with their nonnegative costs.
            public static var edgeReweighted: AlgorithmEventCase<Event, EdgeReweighting> {
                .init {
                    guard case .edgeReweighted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects sources as their search starts.
            public static var dijkstraStarted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .dijkstraStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects sources as their search finishes.
            public static var dijkstraCompleted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .dijkstraCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects the discovery of a negative cycle.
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
            var potentials = RelaxationLabels<Weight>(vertexCount: vertexCount, sources: 0 ..< vertexCount)
            guard potentials.settle(from: 0 ..< vertexCount, along: arcs, cancellation: cancellation) else {
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.negativeCycleDetected)
                return nil
            }
            let offsets = potentials.distances.map { $0 ?? .zero }
            guard let observation else { return offsets }
            for arc in arcs {
                if cancellation.hasRunOut { return nil }
                // Match the relaxation order to avoid negative rounding errors. A cycle that
                // costs nothing can still leave one, because no labels satisfy all its edges.
                let candidate = offsets[arc.source] + RelaxationDistance(arc.edge.cost)
                guard !cancellation.hasRunOut else { return nil }
                let reduced = max(.zero, candidate - offsets[arc.destination])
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
            let (indices, listing) = graph.allPairsIndex()
            let vertices = indices.descriptors.elements
            let cancellation = GraphCancellation(Graph.self)
            guard let (rows, arcs) = capture(graph, indices: indices, cancellation: cancellation, observation: observation) else { return .empty }
            guard let offsets = reweight(arcs, vertexCount: vertices.count, cancellation: cancellation, observation: observation) else {
                return cancellation.hasRunOut ? .empty : .init(status: .negativeCycle)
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
            var incoming = Array(repeating: 0, count: vertices.count)
            var reached: [Int] = []

            func materialize(from source: Vertex, labels: IndexedPropertyMap<Int, Distance?>) -> AllPairsShortestPaths<Vertex, Edge, Weight>.Row? {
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

            var negativeCycle = false
            let result = AllPairsShortestPaths<Vertex, Edge, Weight>(vertices: vertices, listing: listing, cancellation: cancellation) { i, source in
                guard !cancellation.hasRunOut else { return nil }
                observation?.receive(.dijkstraStarted(source))
                guard !cancellation.hasRunOut else { return nil }
                reached.removeAll(keepingCapacity: true)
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
                            reached.append(v)
                        }
                        if settled[v] {
                            needsRepair = true
                            break search
                        }
                        guard !cancellation.hasRunOut else { return nil }
                        best[v] = offer
                        incoming[v] = index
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
                        negativeCycle: {
                            negativeCycle = true
                            observation?.receive(.negativeCycleDetected)
                        }
                    )
                    : materialize(from: source, labels: best)
                guard let row, !cancellation.hasRunOut else { return nil }
                observation?.receive(.dijkstraCompleted(source))
                return cancellation.hasRunOut ? nil : row
            }
            return negativeCycle ? .init(status: .negativeCycle) : result
        }
    }

    extension Johnson.EdgeReweighting: Sendable where Graph.EdgeDescriptor: Sendable, Weight: Sendable {}
    extension Johnson.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, Weight: Sendable {}

    extension Johnson: ShortestPathsForAllPairsAlgorithm, ShortestPathAlgorithm {
        /// Finds the shortest paths between every pair of vertices.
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
