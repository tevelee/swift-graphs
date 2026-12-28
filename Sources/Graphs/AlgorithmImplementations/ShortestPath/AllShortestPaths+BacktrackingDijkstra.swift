#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension AllShortestPathsAlgorithm {
        /// Finds all vertex-simple paths of minimum cost. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        ///
        /// One search records every optimal predecessor before enumerating paths.
        @inlinable
        public static func backtrackingDijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self
        where
            Self == BacktrackingDijkstra<Graph, EdgeWeight>,
            Graph.VertexDescriptor: Hashable
        {
            Dijkstra<Graph, EdgeWeight>(weight: weight).recordingAllPredecessors()
        }

        /// Finds all minimum-cost paths using stored weights. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        /// The search enumerates only vertex-simple paths.
        @_disfavoredOverload
        @inlinable
        public static func backtrackingDijkstra<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == BacktrackingDijkstra<Graph, Graph.Payload>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        {
            Dijkstra<Graph, Graph.Payload>(weight: .value).recordingAllPredecessors()
        }
    }

    /// Backtracking Dijkstra's algorithm for finding all shortest paths with the same minimum cost.
    ///
    /// This algorithm extends Dijkstra's algorithm to track all predecessors that lead to the
    /// optimal cost for each vertex, then backtracks to enumerate all paths with the minimum cost.
    ///
    /// Weights must be nonnegative. Only vertex-simple paths are returned, including when optimal edges form zero-weight cycles.
    /// The search costs O((V + E) log E). Enumeration explores simple predecessor branches and
    /// materializes each complete path in time proportional to its length.
    public struct BacktrackingDijkstra<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >: AllShortestPathsUntilAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        @usableFromInline var rows: SearchRows<Graph>?

        /// The cost definition for edge weights.
        /// Edge costs used for each relaxation.
        public var weight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>

        /// Creates a backtracking Dijkstra all shortest paths algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.configuration = .init(weight)
        }

        /// Finds every minimum-cost simple path to the specified destination.
        @inlinable func algorithm(in graph: Graph) -> BacktrackingDijkstraRun<Graph, EdgeWeight> {
            var result = BacktrackingDijkstraRun(on: graph, edgeWeight: weight)
            result.configuration = configuration
            return result
        }

        @inlinable
        public func allShortestPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
            return algorithm(in: graph).findAllShortestPaths(from: source, to: destination, observation: observation).paths
        }

        /// Finds all shortest paths from source until a condition is met using backtracking Dijkstra.
        ///
        /// - Parameters:
        ///   - source: The source vertex
        ///   - condition: The condition that determines when to stop
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: An array of all shortest paths
        @inlinable
        public func allShortestPaths(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
            let algorithm = algorithm(in: graph)
            let result = algorithm.findAllShortestPaths(from: source, until: condition, observation: observation)
            return result.paths
        }
    }

    extension BacktrackingDijkstra: AlgorithmObserving, ReplayingRowStrategy {}

    extension BacktrackingDijkstra: SingleSourceAllShortestPathsAlgorithm where Graph: VertexListGraph {
        /// Collects all final labels and tied predecessors, without emitting path-found events.
        @inlinable
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ShortestPathsWithAllPredecessors<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
            graph.savedPaths(from: source, sharing: rows) { input in
                algorithm(in: graph).collect(from: source, rows: input, matching: { _ in false }, observation: observation)
            }
        }
    }

    extension Dijkstra where Graph.VertexDescriptor: Hashable {
        /// Records all equally cheap predecessors and finishes the optimal distance level.
        /// If an expansion limit interrupts that level, the result is empty.
        @inlinable public func recordingAllPredecessors() -> BacktrackingDijkstra<Graph, EdgeWeight> {
            var result = BacktrackingDijkstra(weight: weight)
            result.configuration = configuration
            return result
        }
    }

    extension AllShortestPathsAlgorithm {
        /// Append `.recordingAllPredecessors()` to keep equally cheap routes. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @inlinable
        public static func dijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Dijkstra<G, W>
        where Self == BacktrackingDijkstra<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Append `.recordingAllPredecessors()` to keep equally cheap routes. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Dijkstra<G, G.Payload>
        where
            Self == BacktrackingDijkstra<G, G.Payload>,
            G.VertexDescriptor: Hashable,
            G.Payload: NonnegativeWeight
        {
            .init(weight: .value)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension BacktrackingDijkstra: ShortestPathSequenceAlgorithm {
        /// Completes the destination's cost level before reconstructing even the first path.
        @inlinable public func shortestPathSequence(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> AlgorithmResults<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Event> {
            AlgorithmResults { observation in
                guard let labels = algorithm(in: graph).collect(from: source, matching: { $0 == destination }, observation: observation),
                    !labels.goals.isEmpty
                else { return AnyIterator { nil } }
                var paths = graph.predecessorPaths(from: source, to: destination, predecessors: labels.predecessors)
                return AnyIterator {
                    guard let path = paths.next() else { return nil }
                    observation?.receive(.pathFound(.init(vertices: path.vertices, edges: path.edges)))
                    return paths.cancellation.hasRunOut ? nil : path
                }
            }
        }
    }
#endif
