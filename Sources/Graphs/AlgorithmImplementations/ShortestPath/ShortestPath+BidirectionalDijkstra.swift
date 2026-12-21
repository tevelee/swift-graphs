#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Creates a bidirectional Dijkstra shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A bidirectional Dijkstra shortest path algorithm instance.
        @inlinable
        public static func bidirectionalDijkstra<Graph: IncidenceGraph & BidirectionalGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == BidirectionalDijkstraShortestPath<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func bidirectionalDijkstra<Graph: IncidenceGraph & BidirectionalGraph & EdgeValuedGraph>() -> Self
        where
            Self == BidirectionalDijkstraShortestPath<Graph, Nonnegative<Graph.Payload>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        {
            .init(weight: .nonnegative(.value))
        }
    }

    /// Bidirectional Dijkstra's algorithm for finding shortest paths between two vertices.
    ///
    /// Searches from both endpoints until no unseen route can improve the best meeting.
    /// For floating-point distances, if regrouping costs could change a sum, the search
    /// continues from the forward frontier alone. This preserves travel-order addition
    /// without reopening any previously expanded outgoing row.
    ///
    /// - Complexity: O(E log V) where E is the number of edges and V is the number of vertices
    public struct BidirectionalDijkstraShortestPath<
        Graph: IncidenceGraph & BidirectionalGraph,
        EdgeWeight: NonnegativeWeight
    >: ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, EdgeWeight>

        /// Creates a new bidirectional Dijkstra shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.weight = weight
        }

        /// Finds the shortest path from source to destination using bidirectional Dijkstra.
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
            let bidirectionalDijkstra = BidirectionalDijkstraRun(on: graph, edgeWeight: weight)
            let result = bidirectionalDijkstra.shortestPath(from: source, to: destination, observation: observation)
            return result.path
        }
    }

    extension BidirectionalDijkstraShortestPath: AlgorithmObserving {}
#endif
