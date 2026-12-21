#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension AllShortestPathsAlgorithm {
        /// Creates a backtracking Dijkstra algorithm for finding all shortest paths.
        ///
        /// This algorithm finds all paths between two vertices that share the optimal (minimum) cost.
        /// One Dijkstra search records every optimal predecessor, then enumerates the vertex-simple paths.
        ///
        /// - Parameter weight: The cost definition for edge weights
        /// - Returns: A backtracking Dijkstra algorithm instance
        @inlinable
        public static func backtrackingDijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self
        where
            Self == BacktrackingDijkstraAllShortestPathsAlgorithm<Graph, EdgeWeight>,
            Graph.VertexDescriptor: Hashable
        {
            DijkstraSearch<Graph, EdgeWeight>(weight: weight).recordingAllPredecessors()
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func backtrackingDijkstra<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == BacktrackingDijkstraAllShortestPathsAlgorithm<Graph, Nonnegative<Graph.Payload>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        {
            DijkstraSearch<Graph, Nonnegative<Graph.Payload>>(weight: .nonnegative(.value)).recordingAllPredecessors()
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
    public struct BacktrackingDijkstraAllShortestPathsAlgorithm<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >: AllShortestPathsUntilAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        var rows: SearchRows<Graph>?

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
        ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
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
        ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
            let algorithm = algorithm(in: graph)
            let result = algorithm.findAllShortestPaths(from: source, until: condition, observation: observation)
            return result.paths
        }
    }

    extension BacktrackingDijkstraAllShortestPathsAlgorithm: AlgorithmObserving, ReplayingRowStrategy {}

    extension BacktrackingDijkstraAllShortestPathsAlgorithm: SingleSourceAllShortestPathsAlgorithm where Graph: VertexListGraph {
        /// Collects all final labels and tied predecessors, without emitting path-found events.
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

    extension DijkstraSearch where Graph.VertexDescriptor: Hashable {
        /// Records all equally cheap predecessors and finishes the optimal distance level.
        /// If an expansion limit interrupts that level, the result is empty.
        @inlinable public func recordingAllPredecessors() -> BacktrackingDijkstraAllShortestPathsAlgorithm<Graph, EdgeWeight> {
            var result = BacktrackingDijkstraAllShortestPathsAlgorithm(weight: weight)
            result.configuration = configuration
            return result
        }
    }

    extension AllShortestPathsAlgorithm {
        /// Configures Dijkstra before selecting `recordingAllPredecessors()`.
        public static func dijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> DijkstraSearch<G, W>
        where Self == BacktrackingDijkstraAllShortestPathsAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        public static func dijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> DijkstraSearch<G, Nonnegative<G.Payload>>
        where
            Self == BacktrackingDijkstraAllShortestPathsAlgorithm<G, Nonnegative<G.Payload>>,
            G.VertexDescriptor: Hashable,
            G.Payload: AdditiveArithmetic & Comparable
        {
            .init(weight: .nonnegative(.value))
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension BacktrackingDijkstraAllShortestPathsAlgorithm: ShortestPathSequenceAlgorithm {
        /// Completes the destination's cost level before reconstructing even the first path.
        @inlinable public func shortestPathSequence(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> AlgorithmResults<Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Event> {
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
