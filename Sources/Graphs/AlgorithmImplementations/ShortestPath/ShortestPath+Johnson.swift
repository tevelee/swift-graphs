#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Creates a Johnson shortest path algorithm.
        ///
        /// This point query computes the entire all-pairs table. Use `shortestPathsForAllPairs(using:)`
        /// to reuse that work across queries.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Johnson shortest path algorithm instance.
        @inlinable
        public static func johnson<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == JohnsonShortestPath<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    /// A Johnson shortest path algorithm implementation for the ShortestPathAlgorithm protocol.
    ///
    /// This struct wraps the core Johnson algorithm to provide a ShortestPathAlgorithm interface,
    /// making it easy to use Johnson for finding shortest paths in graphs with negative weights.
    ///
    /// - Complexity: O(V^2 log V + VE) where V is the number of vertices and E is the number of edges
    public struct JohnsonShortestPath<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >: ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable,
        Weight: AdditiveArithmetic
    {
        /// The event type for observing algorithm progress.
        public typealias Event = Johnson<Graph, Weight>.Event

        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, Weight>

        /// Creates a new Johnson shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.weight = weight
        }

        /// Finds the shortest path from source to destination using Johnson's algorithm.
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
            let johnson = Johnson(edgeWeight: weight)
            let allPairs = johnson.shortestPathsForAllPairs(in: graph, observation: observation)

            return allPairs.path(from: source, to: destination, in: graph)
        }
    }

    extension JohnsonShortestPath: AlgorithmObserving {}
#endif
