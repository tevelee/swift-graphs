#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    /// A strategy that answers a single query with a ``ContractionHierarchy``.
    ///
    /// Each query prepares the graph it receives. For repeated queries on a fixed graph,
    /// prepare it once with `graph.contractionHierarchy(weight:)` and call `shortestPath(from:to:)` on the result.
    public struct ContractionHierarchyShortestPath<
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
        @inlinable
        public init(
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
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? {
            let hierarchy = ContractionHierarchy.prepare(graph: graph, weight: weight, vertexRank: vertexRank)
            if graph.hasRunOut { return nil }
            return hierarchy.shortestPath(from: source, to: destination)
        }
    }

#endif
