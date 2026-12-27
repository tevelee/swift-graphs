#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension CentralityAlgorithm {
        /// Creates a betweenness centrality algorithm.
        ///
        /// Betweenness centrality measures how often a vertex appears on shortest paths
        /// between other vertices. Vertices with high betweenness act as bridges or bottlenecks.
        ///
        /// - Parameter normalized: Whether to normalize values (default: true)
        /// - Returns: A new betweenness centrality algorithm
        @inlinable
        public static func betweenness<Graph: IncidenceGraph & VertexListGraph>(
            normalized: Bool = true
        ) -> Self where Self == BetweennessCentrality<Graph>, Graph.VertexDescriptor: Hashable {
            .betweenness(normalized: normalized, isDirected: true)
        }

        /// Computes betweenness using ordered or unordered vertex pairs.
        ///
        /// Set `isDirected` to `false` when each undirected edge is stored in both directions.
        /// This halves raw scores to count each pair once. Normalized scores are the same
        /// under either convention. The strategy always follows the stored outgoing edges.
        @inlinable
        public static func betweenness<Graph: IncidenceGraph & VertexListGraph>(
            normalized: Bool = true,
            isDirected: Bool
        ) -> Self where Self == BetweennessCentrality<Graph>, Graph.VertexDescriptor: Hashable {
            .init(normalized: normalized, isDirected: isDirected)
        }
    }
#endif
