#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension AllShortestPathsUntilAlgorithm {
        /// Creates a backtracking Dijkstra algorithm for finding all shortest paths until a condition is met.
        ///
        /// This algorithm finds all paths from source to vertices that satisfy a condition and share the optimal (minimum) cost.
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
            .init(weight: weight)
        }
    }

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
            .init(weight: weight)
        }
    }

    /// An all shortest paths algorithm based on backtracking Dijkstra.
    public struct BacktrackingDijkstraAllShortestPathsAlgorithm<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >: AllShortestPathsUntilAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// The event type for observing algorithm progress.
        public typealias Event = BacktrackingDijkstra<Graph, EdgeWeight>.Event

        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, EdgeWeight>

        /// Creates a backtracking Dijkstra all shortest paths algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.weight = weight
        }

        /// Finds every minimum-cost simple path to the specified destination.
        @inlinable
        public func allShortestPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
            BacktrackingDijkstra(on: graph, edgeWeight: weight)
                .findAllShortestPaths(from: source, to: destination, observation: observation).paths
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
            let algorithm = BacktrackingDijkstra(on: graph, edgeWeight: weight)
            let result = algorithm.findAllShortestPaths(from: source, until: condition, observation: observation)
            return result.paths
        }
    }

    extension BacktrackingDijkstraAllShortestPathsAlgorithm: AlgorithmObserving {}
#endif
