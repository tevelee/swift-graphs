#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    /// Reverse Cuthill-McKee Ordering algorithm.
    ///
    /// This algorithm reorders the vertices of a graph to reduce the bandwidth of its adjacency matrix.
    /// It uses breadth-first search starting from a vertex with minimum degree, enqueuing adjacent
    /// vertices in order of increasing degree. The reverse ordering often produces better results
    /// with less fill-in during matrix operations.
    ///
    /// Bandwidth depends only on which vertices are joined, so edges are followed in both directions, and a
    /// vertex's degree is its number of neighbors. Parallel edges and loops do not change the ordering.
    ///
    /// - Complexity: O(V + E log D), where D is the largest number of neighbors of a vertex.
    public struct ReverseCuthillMcKee<
        Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph
    >: Sendable where Graph.VertexDescriptor: Hashable {

        /// An event emitted while Reverse Cuthill-McKee ordering advances.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// Ordering of a connected component started from a vertex.
            case componentStarted(Graph.VertexDescriptor)
            /// A vertex was examined.
            case vertexExamined(Graph.VertexDescriptor)
            /// A vertex was enqueued with its number of neighbors.
            case vertexEnqueued(vertex: Graph.VertexDescriptor, degree: Int)
            /// A vertex was dequeued.
            case vertexDequeued(Graph.VertexDescriptor)
        }

        /// Typed selectors for Reverse Cuthill-McKee events.
        public enum EventCases {
            /// Selects component starts.
            public static var componentStarted: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .componentStarted(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .vertexExamined
            }

            /// Selects enqueued vertices and their degrees.
            public static var vertexEnqueued: AlgorithmEventCase<Event, (vertex: Graph.VertexDescriptor, degree: Int)> {
                .init {
                    guard case .vertexEnqueued(let vertex, let degree) = $0 else { return nil }
                    return (vertex, degree)
                }
            }

            /// Selects dequeued vertices.
            public static var vertexDequeued: AlgorithmEventCase<Event, Graph.VertexDescriptor> {
                .init {
                    guard case .vertexDequeued(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// Creates a new Reverse Cuthill-McKee Ordering algorithm.
        @inlinable
        public init() {}

        /// Orders vertices using the Reverse Cuthill-McKee algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to order vertices for
        ///   - observation: An optional algorithm observation.
        /// - Returns: An array of vertex descriptors in the computed order
        @inlinable
        public func vertexOrder(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> [Graph.VertexDescriptor] {
            orderRows(in: graph, observation: observation)
        }

        @inlinable
        func orderPreparedRows<Rows: IncidenceGraph<Graph.VertexDescriptor, Graph.EdgeDescriptor> & BidirectionalGraph & VertexListGraph>(
            in graph: Rows,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor] {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return [] }
            let vertices = UniqueElements(graph.vertices())
            var neighbors: [Int] = []
            var rows: [Range<Int>] = []
            rows.reserveCapacity(vertices.count)
            var minimumDegree = Int.max
            var seenInRow = Array(repeating: -1, count: vertices.count)
            for position in vertices.indices {
                guard !cancellation.hasRunOut else { return [] }
                let vertex = vertices[position]
                let start = neighbors.count
                // Match weakNeighbors order without building a set per row.
                // Mark the vertex itself first so loops never contribute to degree.
                seenInRow[position] = position
                func appendNeighbor(_ neighbor: Graph.VertexDescriptor) {
                    guard let next = vertices.firstIndex(of: neighbor), seenInRow[next] != position else { return }
                    seenInRow[next] = position
                    neighbors.append(next)
                }
                for successor in graph.successors(of: vertex) { appendNeighbor(successor) }
                guard !cancellation.hasRunOut else { return [] }
                for predecessor in graph.predecessors(of: vertex) { appendNeighbor(predecessor) }
                rows.append(start ..< neighbors.count)
                minimumDegree = min(minimumDegree, neighbors.count - start)
            }

            var visited = IndexedPropertyMap<Int, Int?>(count: vertices.count, repeating: nil)
            var ordering: [Graph.VertexDescriptor] = []
            ordering.reserveCapacity(vertices.count)
            var sortedNeighbors: [Int] = []
            for root in vertices.indices {
                while visited[root] == nil {
                    guard !cancellation.hasRunOut else { return [] }
                    // Row construction is complete. Reuse its marks to record
                    // the positions visited while choosing the component start.
                    let start = cuthillMcKeeStart(
                        from: root,
                        rows: rows,
                        neighbors: neighbors,
                        minimumDegree: minimumDegree,
                        visited: &visited,
                        component: &seenInRow,
                        cancellation: cancellation
                    )
                    guard !cancellation.hasRunOut else { return [] }
                    observation?.receive(.componentStarted(vertices[start]))
                    breadthFirstDistances(
                        fromAnyOf: CollectionOfOne(start),
                        storingIn: &visited,
                        entries: { vertex in
                            cuthillMcKeeNeighbors(neighbors[rows[vertex]], rows: rows, scratch: &sortedNeighbors)
                        },
                        project: { $0 },
                        cancellation: cancellation,
                        onDiscovery: { vertex, _ in
                            observation?.receive(.vertexEnqueued(vertex: vertices[vertex], degree: rows[vertex].count))
                            return !cancellation.hasRunOut
                        },
                        onExamination: { vertex in
                            ordering.append(vertices[vertex])
                            observation?.receive(.vertexExamined(vertices[vertex]))
                            guard !cancellation.hasRunOut else { return false }
                            observation?.receive(.vertexDequeued(vertices[vertex]))
                            return !cancellation.hasRunOut
                        }
                    )
                }
            }
            guard !cancellation.hasRunOut else { return [] }
            return ordering.reversed()
        }
    }

    extension ReverseCuthillMcKee.Event: Sendable where Graph.VertexDescriptor: Sendable {}

    // The exploratory search uses incidence order. Only the ordering pass
    // needs a stable degree sort, and it consumes each row before the next.
    @usableFromInline @inline(never)
    func cuthillMcKeeNeighbors(
        _ row: ArraySlice<Int>,
        rows: [Range<Int>],
        scratch: inout [Int]
    ) -> ArraySlice<Int> {
        guard row.count > 1 else { return row }
        var previous = 0
        for next in row {
            let degree = rows[next].count
            if degree < previous {
                scratch.removeAll(keepingCapacity: true)
                scratch.append(contentsOf: row)
                scratch.sort { rows[$0].count < rows[$1].count }
                return scratch[...]
            }
            previous = degree
        }
        return row
    }

    // Keep this integer-only traversal separate from the generic ordering pass.
    @usableFromInline @inline(never)
    func cuthillMcKeeStart(
        from root: Int,
        rows: [Range<Int>],
        neighbors: [Int],
        minimumDegree: Int,
        visited: inout IndexedPropertyMap<Int, Int?>,
        component: inout [Int],
        cancellation: GraphCancellation
    ) -> Int {
        guard rows[root].count > minimumDegree else { return root }
        var count = 0
        var start = root
        breadthFirstDistances(
            fromAnyOf: CollectionOfOne(root),
            storingIn: &visited,
            entries: { neighbors[rows[$0]] },
            project: { $0 },
            cancellation: cancellation,
            // FIFO discovery order breaks degree ties just like examination order.
            // Record even queued vertices so an early exit leaves no visit marks.
            until: { vertex in
                component[count] = vertex
                count += 1
                if rows[vertex].count < rows[start].count { start = vertex }
                return rows[start].count == minimumDegree
            }
        )
        guard !cancellation.hasRunOut else { return root }
        // Undo only the exploratory visits. Earlier components must stay
        // marked even if the two incidence directions disagree.
        for index in 0 ..< count { visited[component[index]] = nil }
        return start
    }

#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ReverseCuthillMcKee.Event: VertexExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }
    }
#endif
