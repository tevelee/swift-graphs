#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    /// Yen's algorithm for finding K shortest paths between two vertices.
    ///
    /// Yen's algorithm finds the K shortest paths between a source and destination vertex
    /// by iteratively finding the shortest path and then finding alternative paths
    /// by excluding edges from previous paths. Weights must be nonnegative. Every returned
    /// path is vertex-simple, and parallel edges can distinguish paths with the same vertices.
    ///
    /// From the second path on, the ranking keeps the outgoing edges and costs that it reads and measures
    /// how far vertices near the source are from the destination. The searches for all further paths share
    /// both, which takes up to O(V + E) space.
    ///
    /// - Complexity: O(K * V * (E + V log V)) where K is the number of paths, V is the number of vertices, and E is the number of edges
    public struct Yen<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// Edge costs used for every query.
        public let weight: CostDefinition<Graph, EdgeWeight>

        /// A priority queue item for Yen's algorithm.
        @usableFromInline struct PriorityItem {
            /// The path.
            @usableFromInline let path: GraphPath<Vertex, Edge>
            /// The cost of the path.
            @usableFromInline let cost: Cost<Weight>

            /// Creates a new priority item.
            @inlinable
            init(path: GraphPath<Vertex, Edge>, cost: Cost<Weight>) {
                self.path = path
                self.cost = cost
            }
        }

        /// A candidate path and its cost.
        public struct Candidate {
            /// The candidate path.
            public let path: GraphPath<Vertex, Edge>
            /// The candidate path's cost.
            public let cost: Cost<Weight>

            /// Creates a candidate payload.
            @inlinable
            init(path: GraphPath<Vertex, Edge>, cost: Cost<Weight>) {
                self.path = path
                self.cost = cost
            }
        }

        /// An event emitted while Yen's algorithm runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The initial shortest path was found.
            case pathFound(GraphPath<Vertex, Edge>)
            /// A candidate path was added to the priority queue.
            case candidateAdded(Candidate)
            /// A candidate path was selected for the result.
            case pathSelected(Candidate)
        }

        /// Selectors for Yen events.
        public enum EventCases {
            /// Selects the initially found path.
            public static var pathFound: AlgorithmEventCase<Event, GraphPath<Vertex, Edge>> {
                .init {
                    guard case .pathFound(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects added candidates.
            public static var candidateAdded: AlgorithmEventCase<Event, Candidate> {
                .init {
                    guard case .candidateAdded(let value) = $0 else { return nil }
                    return value
                }
            }
            /// Selects selected paths.
            public static var pathSelected: AlgorithmEventCase<Event, Candidate> {
                .init {
                    guard case .pathSelected(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// Creates a new Yen algorithm instance.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(
            weight: CostDefinition<Graph, EdgeWeight>
        ) {
            self.weight = weight
        }

        /// Finds the K shortest paths between two vertices.
        ///
        /// - Parameters:
        ///   - source: The source vertex.
        ///   - destination: The destination vertex.
        ///   - k: The number of shortest paths to find.
        ///   - graph: The graph to search in.
        ///   - observation: An optional observation of the algorithm's progress.
        /// - Returns: An array of the K shortest paths.
        @inlinable
        public func kShortestPaths(
            from source: Vertex,
            to destination: Vertex,
            k: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> [GraphPath<Vertex, Edge>] {
            guard k > 0 else { return [] }
            var paths = Ranking()
            while paths.result.count < k {
                guard nextPath(from: source, to: destination, in: graph, ranking: &paths, observation: observation) != nil else { break }
            }
            return paths.cancellation.hasRunOut ? [] : paths.result
        }
    }

    extension Yen.Candidate: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}
    extension Yen.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}

    extension AllPathsAlgorithm {
        /// Enumerates simple paths in nondecreasing cost order.
        @_disfavoredOverload
        @inlinable
        public static func yen<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == Yen<G, W>, G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func yen<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == Yen<G, G.Payload>, G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension Yen: AllPathsAlgorithm {
        /// Finds the first route with Dijkstra. Each subsequent request considers
        /// deviations from the last route and keeps the remaining candidates queued.
        @inlinable public func allPaths(from source: Vertex, to destination: Vertex, in graph: Graph) -> AlgorithmResults<GraphPath<Vertex, Edge>, Event> {
            AlgorithmResults { observation in
                var paths = Ranking()
                return AnyIterator {
                    nextPath(from: source, to: destination, in: graph, ranking: &paths, observation: observation)
                }
            }
        }

        // Yen needs earlier routes to exclude matching prefixes. The bounded query
        // returns that same array instead of assembling a second copy from a prefix.
        @usableFromInline
        struct Ranking {
            /// A queued route and the index of the first edge where it left the route it came from.
            @usableFromInline
            struct Entry: Comparable {
                @usableFromInline let item: PriorityItem
                @usableFromInline let deviation: Int

                @inlinable
                init(item: PriorityItem, deviation: Int) {
                    self.item = item
                    self.deviation = deviation
                }

                // Only the cost orders the queue, so equal costs leave it in the same order as the items alone.
                @inlinable static func == (lhs: Self, rhs: Self) -> Bool { lhs.item == rhs.item }
                @inlinable static func < (lhs: Self, rhs: Self) -> Bool { lhs.item < rhs.item }
            }

            @usableFromInline let cancellation = GraphCancellation(Graph.self)
            @usableFromInline let rows = SearchRows<Graph>.forReopening()
            @usableFromInline var result: [GraphPath<Vertex, Edge>] = []
            @usableFromInline var candidates = Heap<Entry>()
            /// Where the last route in `result` left the route it came from.
            @usableFromInline var deviation = 0
            @usableFromInline var seen: Set<[Edge]> = []
            /// Looks for the alternatives. The first path does not need it.
            @usableFromInline var search: SpurSearch<Graph, EdgeWeight>?

            @inlinable init() {}
        }

        @inlinable
        func nextPath(
            from source: Vertex,
            to destination: Vertex,
            in graph: Graph,
            ranking: inout Ranking,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Vertex, Edge>? {
            guard !ranking.cancellation.hasRunOut, source != destination else { return nil }
            guard let previous = ranking.result.last else {
                guard let first = initialPath(from: source, to: destination, in: graph, rows: ranking.rows, observation: observation) else { return nil }
                ranking.result.append(first)
                ranking.seen.insert(first.edges)
                return first
            }
            var search = ranking.search ?? SpurSearch(from: source, to: destination, in: graph, weight: weight, rows: ranking.rows)
            // Hold the only reference, so that the search does not copy its rows.
            ranking.search = nil
            var matchingPrefix = ranking.result
            var closed: [Int] = []
            var rootCost = Weight.zero

            func extendPrefix(at index: Int) {
                let rootEdge = previous.edges[index]
                let vertex = search.index(of: previous.vertices[index])
                search.isClosed[vertex] = true
                closed.append(vertex)
                rootCost += search.price(of: rootEdge)
                matchingPrefix.removeAll { $0.edges[index] != rootEdge || $0.edges.count == index + 1 }
            }

            for index in previous.edges.indices {
                guard !ranking.cancellation.hasRunOut else { return nil }
                let spur = previous.vertices[index]
                // The route shares every edge before its deviation with the route it came from. Those
                // prefixes exclude the same edges as their last search, which already queued its result.
                guard index >= ranking.deviation else {
                    extendPrefix(at: index)
                    continue
                }
                // Only paths sharing the exact root edges can forbid their next edge.
                // Parallel edges can produce distinct paths with identical vertex lists.
                let removed = Set(matchingPrefix.map { $0.edges[index] })
                // Seed the spur with its prefix cost so floating-point weights accumulate
                // in the same order as the edges of the complete path.
                if let match = search.route(from: spur, at: rootCost, excluding: removed) {
                    guard !ranking.cancellation.hasRunOut, !match.steps.isEmpty else { return nil }
                    let path = GraphPath(from: source, following: match.steps, after: (previous, index))
                    if ranking.seen.insert(path.edges).inserted {
                        let cost = Cost.finite(match.cost)
                        ranking.candidates.insert(.init(item: .init(path: path, cost: cost), deviation: index))
                        observation?.receive(.candidateAdded(.init(path: path, cost: cost)))
                    }
                }

                // Only the next spur needs a longer prefix.
                guard !ranking.cancellation.hasRunOut else { return nil }
                if index + 1 == previous.edges.count { break }
                extendPrefix(at: index)
            }

            for vertex in closed { search.isClosed[vertex] = false }
            ranking.search = search
            guard !ranking.cancellation.hasRunOut, let entry = ranking.candidates.popMin() else { return nil }
            let next = entry.item
            observation?.receive(.pathSelected(.init(path: next.path, cost: next.cost)))
            guard !ranking.cancellation.hasRunOut else { return nil }
            ranking.result.append(next.path)
            ranking.deviation = entry.deviation
            return next.path
        }
    }

    extension Yen: KShortestPathsAlgorithm, ShortestPathAlgorithm, AlgorithmObserving {
        /// Finds the initial route without ranking alternatives. From a vertex to
        /// itself this returns the single vertex and no edges.
        @inlinable
        public func shortestPath(
            from source: Vertex,
            to destination: Vertex,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Vertex, Edge>? {
            initialPath(from: source, to: destination, in: graph, rows: nil, observation: observation)
        }

        @inlinable
        func initialPath(
            from source: Vertex,
            to destination: Vertex,
            in graph: Graph,
            rows: SearchRows<Graph>?,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Vertex, Edge>? {
            var search = Dijkstra(weight: weight)
            search.rows = rows
            guard let first = graph.shortestPath(from: source, to: destination, using: search), !graph.hasRunOut else { return nil }
            observation?.receive(.pathFound(first))
            return graph.hasRunOut ? nil : first
        }
    }

    extension Yen.PriorityItem: Equatable {
        @inlinable
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.cost == rhs.cost
        }
    }

    extension Yen.PriorityItem: Comparable {
        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }

#endif
