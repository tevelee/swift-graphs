#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    /// A `ShortestPathAlgorithm` adapter for `ContractionHierarchy`.
    ///
    /// Use the `.contractionHierarchy(weight:)` static factory on `ShortestPathAlgorithm` to create one,
    /// then pass it to `graph.shortestPath(from:to:using:)` just like `.dijkstra(weight:)`.
    ///
    /// Each query prepares the graph it receives, including its current edge weights.
    /// For repeated queries on a fixed graph, build a hierarchy once with `graph.contractionHierarchy(weight:)`.
    ///
    /// ```swift
    /// let path = graph.shortestPath(from: a, to: b, using: .contractionHierarchy(weight: .nonnegative(.property(\.cost))))
    /// ```
    public struct ContractionHierarchyAlgorithm<
        G: IncidenceGraph & BidirectionalGraph & VertexListGraph,
        EdgeWeight: NonnegativeWeight
    >: ShortestPathAlgorithm
    where G.VertexDescriptor: Hashable {

        public typealias Graph = G
        /// No observation support — CH query events are not exposed via the algorithm protocol.
        public typealias Event = Never

        /// The edge weight function supplied at construction time.
        @usableFromInline let weight: CostDefinition<G, EdgeWeight>
        /// Optional vertex contraction order override.
        @usableFromInline let vertexRank: ((G.VertexDescriptor) -> Int)?

        /// Creates a contraction hierarchy strategy.
        ///
        /// - Parameters:
        ///   - weight: Edge weight function. All weights must be non-negative.
        ///   - vertexRank: Optional contraction order override. When `nil`, the edge-difference
        ///     heuristic is used automatically.
        @usableFromInline
        init(
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((G.VertexDescriptor) -> Int)? = nil
        ) {
            self.weight = weight
            self.vertexRank = vertexRank
        }

        /// Prepares the graph and finds the shortest path. Hierarchy queries emit no events.
        @inlinable
        public func shortestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Never>?
        ) -> Path<G.VertexDescriptor, G.EdgeDescriptor>? {
            let hierarchy = ContractionHierarchy.prepare(graph: graph, weight: weight, vertexRank: vertexRank)
            if graph.hasRunOut { return nil }
            return hierarchy.shortestPath(from: source, to: destination)
        }
    }

    extension ShortestPathAlgorithm {

        /// Prepares a contraction hierarchy for each shortest-path query.
        ///
        /// To reuse preprocessing on a fixed graph, use `graph.contractionHierarchy(weight:)` instead.
        ///
        /// - Parameters:
        ///   - weight: Edge weight function. All weights must be non-negative.
        ///   - vertexRank: Optional contraction order override.
        /// - Returns: A `ContractionHierarchyAlgorithm` instance.
        @inlinable
        public static func contractionHierarchy<
            G: IncidenceGraph & BidirectionalGraph & VertexListGraph,
            EdgeWeight: NonnegativeWeight
        >(
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((G.VertexDescriptor) -> Int)? = nil
        ) -> Self
        where
            Self == ContractionHierarchyAlgorithm<G, EdgeWeight>,
            G.VertexDescriptor: Hashable
        {
            .init(weight: weight, vertexRank: vertexRank)
        }
    }

#endif
