#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Creates a Floyd-Warshall shortest path algorithm.
        ///
        /// This point query computes the entire all-pairs table. Use `shortestPathsForAllPairs(using:)`
        /// to reuse that work across queries.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Floyd-Warshall shortest path algorithm instance.
        @inlinable
        public static func floydWarshall<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == FloydWarshallShortestPath<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    /// A Floyd-Warshall shortest path algorithm implementation for the ShortestPathAlgorithm protocol.
    ///
    /// This struct wraps the core Floyd-Warshall algorithm to provide a ShortestPathAlgorithm interface,
    /// making it easy to use Floyd-Warshall for finding shortest paths between all pairs of vertices.
    ///
    /// - Complexity: O(V^3) where V is the number of vertices
    public struct FloydWarshallShortestPath<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >: ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The event type for observing algorithm progress.
        public typealias Event = FloydWarshall<Graph, Weight>.Event

        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, Weight>

        /// Creates a new Floyd-Warshall shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.weight = weight
        }

        /// Finds the shortest path from source to destination using Floyd-Warshall.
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
            let floydWarshall = FloydWarshall(on: graph, edgeWeight: weight)
            let allPairs = floydWarshall.shortestPathsForAllPairs(observation: observation)

            return allPairs.path(from: source, to: destination, in: graph)
        }
    }

    extension FloydWarshallShortestPath: AlgorithmObserving {}
#endif
