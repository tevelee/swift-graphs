#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Creates a Yen shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Yen shortest path algorithm instance.
        @inlinable
        public static func yen<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == YenShortestPath<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    /// A Yen shortest path algorithm implementation for the ShortestPathAlgorithm protocol.
    ///
    /// This struct wraps the core Yen algorithm to provide a ShortestPathAlgorithm interface,
    /// making it easy to use Yen for finding the shortest path (first of k shortest paths).
    ///
    /// - Complexity: O(k * V * (E + V log V)) where k is the number of paths, V is vertices, E is edges
    public struct YenShortestPath<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >: ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// The event type for observing algorithm progress.
        public typealias Event = Yen<Graph, EdgeWeight>.Event

        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, EdgeWeight>

        /// Creates a new Yen shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.weight = weight
        }

        /// Finds the shortest path from source to destination using Yen's algorithm.
        ///
        /// - Parameters:
        ///   - source: The source vertex
        ///   - destination: The destination vertex
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: The shortest path, if one exists
        @inlinable
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            let yen = Yen(edgeWeight: weight)
            let paths = yen.kShortestPaths(from: source, to: destination, k: 1, in: graph, observation: observation)
            return paths.first
        }
    }

    extension YenShortestPath: AlgorithmObserving {}
#endif
