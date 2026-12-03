#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Yen's algorithm for finding K shortest paths between two vertices.
    ///
    /// Yen's algorithm finds the K shortest paths between a source and destination vertex
    /// by iteratively finding the shortest path and then finding alternative paths
    /// by excluding edges from previous paths. Weights must be nonnegative. Every returned
    /// path is vertex-simple, and parallel edges can distinguish paths with the same vertices.
    ///
    /// - Complexity: O(K * V * (E + V log V)) where K is the number of paths, V is the number of vertices, and E is the number of edges
    public struct Yen<
        Graph: IncidenceGraph,
        Weight: Numeric & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable,
        Weight.Magnitude == Weight
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// A priority queue item for Yen's algorithm.
        public struct PriorityItem {
            /// The path.
            public let path: Path<Vertex, Edge>
            /// The cost of the path.
            public let cost: Cost<Weight>

            /// Creates a new priority item.
            @inlinable
            public init(path: Path<Vertex, Edge>, cost: Cost<Weight>) {
                self.path = path
                self.cost = cost
            }
        }

        /// A candidate path and its cost.
        public struct Candidate {
            /// The candidate path.
            public let path: Path<Vertex, Edge>
            /// The candidate path's cost.
            public let cost: Cost<Weight>

            /// Creates a candidate payload.
            @inlinable
            public init(path: Path<Vertex, Edge>, cost: Cost<Weight>) {
                self.path = path
                self.cost = cost
            }
        }

        /// An event emitted while Yen's algorithm runs.
        public enum Event {
            /// The initial shortest path was found.
            case pathFound(Path<Vertex, Edge>)
            /// A candidate path was added to the priority queue.
            case candidateAdded(Candidate)
            /// A candidate path was selected for the result.
            case pathSelected(Candidate)
        }

        /// Selectors for Yen events.
        public enum EventCases {
            /// Selects the initially found path.
            public static var pathFound: AlgorithmEventCase<Event, Path<Vertex, Edge>> {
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
        /// - Parameter edgeWeight: The cost definition for edge weights.
        @inlinable
        public init(
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.edgeWeight = edgeWeight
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
        ) -> [Path<Vertex, Edge>] {
            guard k > 0, source != destination,
                let first = graph.shortestPath(from: source, to: destination, using: .dijkstra(weight: edgeWeight))
            else { return [] }
            observation?.receive(.pathFound(first))
            if k == 1 { return [first] }

            var result = [first]
            var candidates = PriorityQueue<PriorityItem>()
            var seen: Set<[Edge]> = [first.edges]
            let spurWeight = CostDefinition<FilteredGraphView<Graph>, Weight> { edge, view in
                edgeWeight.costToExplore(edge, view.base)
            }

            while result.count < k {
                let previous = result[result.count - 1]
                var matchingPrefix = result
                var rootVertices: Set<Vertex> = []
                var rootCost = Weight.zero

                for index in previous.edges.indices {
                    let spur = previous.vertices[index]
                    // Only paths sharing the exact root edges can forbid their next edge.
                    // Parallel edges can produce distinct paths with identical vertex lists.
                    let removed = Set(matchingPrefix.map { $0.edges[index] })
                    let view = graph.filtered(
                        includeVertex: { [rootVertices] in !rootVertices.contains($0) },
                        includeEdge: { !removed.contains($0) }
                    )
                    // Seed the spur with its prefix cost so floating-point weights accumulate
                    // in the same order as the edges of the complete path.
                    let iterator = Dijkstra<FilteredGraphView<Graph>, Weight>.Iterator(
                        graph: view,
                        source: spur,
                        edgeWeight: spurWeight,
                        initialDistance: rootCost
                    )
                    if let match = IteratorSequence(iterator).first(where: { $0.currentVertex == destination }) {
                        let path = Path(from: source, following: match.path(to: destination, in: graph), after: (previous, index))
                        if seen.insert(path.edges).inserted {
                            let cost = match.distance(of: destination)
                            candidates.enqueue(.init(path: path, cost: cost))
                            observation?.receive(.candidateAdded(.init(path: path, cost: cost)))
                        }
                    }

                    let rootEdge = previous.edges[index]
                    rootVertices.insert(spur)
                    rootCost += edgeWeight.costToExplore(rootEdge, graph)
                    matchingPrefix.removeAll { $0.edges[index] != rootEdge || $0.edges.count == index + 1 }
                }

                guard let next = candidates.dequeue() else { break }
                result.append(next.path)
                observation?.receive(.pathSelected(.init(path: next.path, cost: next.cost)))
            }
            return result
        }
    }

    extension Yen: KShortestPathsAlgorithm, AlgorithmObserving {}

    extension Yen.PriorityItem: Equatable {
        @inlinable
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.path.vertices == rhs.path.vertices
        }
    }

    extension Yen.PriorityItem: Comparable {
        @inlinable
        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }

#endif
